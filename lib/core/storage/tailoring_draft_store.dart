import 'dart:async';
import 'dart:convert';

import '../../features/tailoring/data/models/tailoring_local_draft.dart';
import 'secure_storage_service.dart';

/// مخزن مسودات إنشاء فواتير التفصيل فوق التخزين الآمن — بلا تبعية جديدة.
/// The cutting-bill creation draft store over secure storage — no new dependency.
///
/// ── كل مسودة مفتاح مستقل `ky_tailoring_draft_<draftId>`، وفهرس واحد مرتب
///    بالأحدث يحمل ما يكفي لعرض القائمة. لا تعارض بين المسودات على القرص،
///    وكل قراءة/كتابة للفهرس تمرّ عبر قفل واحد فلا تتلف.
/// ── Each draft has its own key, and one newest-first index carries what the list
///    needs. Drafts never collide on disk, and every index read/write passes
///    through one lock so the index cannot be corrupted by concurrent writes.
class TailoringDraftStore {
  static const int maxDrafts = 5;

  /// سقف حجم JSON للمسودة الواحدة — فوقه لا تُكتب مسودة تالفة.
  /// The per-draft JSON ceiling — above it no draft is written rather than a bad one.
  static const int maxDraftChars = 256 * 1024;

  final SecureStorageService _storage;

  TailoringDraftStore([SecureStorageService? storage])
    : _storage = storage ?? SecureStorageService();

  Future<void> _indexLock = Future<void>.value();

  /// تنفيذ عملية ذرّية واحدة على الفهرس — لا فقدان ولا تلف عند التزامن.
  /// Run one atomic index operation — no loss or corruption under concurrency.
  Future<T> _locked<T>(Future<T> Function() action) {
    final previous = _indexLock;
    final gate = Completer<void>();
    _indexLock = gate.future;

    return previous
        .then((_) => action())
        .whenComplete(() {
          if (!gate.isCompleted) gate.complete();
        });
  }

  Future<List<TailoringDraftIndexEntry>> _readIndex() async {
    final raw = await _storage.getTailoringDraftIndex();
    return _decodeIndex(raw);
  }

  List<TailoringDraftIndexEntry> _decodeIndex(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return [
        for (final item in decoded)
          if (TailoringDraftIndexEntry.tryParse(item) case final entry?) entry,
      ];
    } catch (_) {
      return [];
    }
  }

  Future<void> _writeIndex(List<TailoringDraftIndexEntry> entries) async {
    entries.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    await _storage.saveTailoringDraftIndex(
      jsonEncode([for (final entry in entries) entry.toJson()]),
    );
  }

  /// فهرس المسودات مرتّباً بالأحدث / the drafts index, newest first.
  Future<List<TailoringDraftIndexEntry>> listIndex() =>
      _locked(() async => _readIndex());

  /// قراءة مسودة — المسودة التالفة أو قديمة الإصدار تُحذف صامتةً (شفاء ذاتي).
  /// Read one draft — a damaged or older-version draft is deleted silently (self-healing).
  Future<TailoringLocalDraft?> read(String draftId) async {
    final raw = await _storage.getTailoringDraft(draftId);
    if (raw == null || raw.trim().isEmpty) return null;

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) throw const FormatException('not a map');
      return TailoringLocalDraft.fromJson(Map<String, dynamic>.from(decoded));
    } catch (_) {
      await delete(draftId);
      return null;
    }
  }

  /// أجدد مسودة محفوظة / the newest stored draft.
  Future<TailoringLocalDraft?> readLatest() async {
    final index = await listIndex();
    if (index.isEmpty) return null;
    return read(index.first.draftId);
  }

  /// كتابة مسودة ثم تحديث الفهرس وبتر الأقدم عند تجاوز الحد.
  /// Write a draft, refresh the index, and evict the oldest beyond the cap.
  /// Returns false when the payload is too large to be stored safely.
  Future<bool> save(TailoringLocalDraft draft) {
    return _locked(() async {
      final json = jsonEncode(draft.toJson());
      if (json.length > maxDraftChars) return false;

      await _storage.saveTailoringDraft(draft.draftId, json);

      final index = await _readIndex();
      index.removeWhere((entry) => entry.draftId == draft.draftId);
      index.insert(0, draft.indexEntry);
      index.sort((a, b) => b.savedAt.compareTo(a.savedAt));
      while (index.length > maxDrafts) {
        final evicted = index.removeLast();
        await _storage.deleteTailoringDraft(evicted.draftId);
      }
      await _writeIndex(index);
      return true;
    });
  }

  /// حذف مسودة وفهرسها / delete a draft and its index entry.
  Future<void> delete(String draftId) {
    return _locked(() async {
      await _storage.deleteTailoringDraft(draftId);
      final index = await _readIndex();
      final before = index.length;
      index.removeWhere((entry) => entry.draftId == draftId);
      if (index.length != before) await _writeIndex(index);
    });
  }

  /// حذف كل المسودات والفهرس / delete every draft and the index.
  Future<void> purgeAll() {
    return _locked(() async {
      final index = await _readIndex();
      for (final entry in index) {
        await _storage.deleteTailoringDraft(entry.draftId);
      }
      await _storage.deleteTailoringDraftIndex();
    });
  }
}
