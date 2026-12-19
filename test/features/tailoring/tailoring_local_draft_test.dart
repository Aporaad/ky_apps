import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/core/storage/tailoring_draft_store.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_local_draft.dart';

/// تخزين آمن وهمي في الذاكرة — يغطي مفاتيح المسودات وحدها بلا قنوات منصة.
/// In-memory fake secure storage — covers the draft keys only, no platform channels.
class _FakeDraftStorage extends SecureStorageService {
  final Map<String, String> drafts = {};
  String? index;

  @override
  Future<void> saveTailoringDraft(String draftId, String json) async {
    drafts[draftId] = json;
  }

  @override
  Future<String?> getTailoringDraft(String draftId) async => drafts[draftId];

  @override
  Future<void> deleteTailoringDraft(String draftId) async {
    drafts.remove(draftId);
  }

  @override
  Future<void> saveTailoringDraftIndex(String json) async => index = json;

  @override
  Future<String?> getTailoringDraftIndex() async => index;

  @override
  Future<void> deleteTailoringDraftIndex() async => index = null;
}

void main() {
  group('TailoringLocalDraft roundtrip', () {
    TailoringModelDraft sampleModel() {
      final model =
          TailoringModelDraft(family: 3)
            ..tailorGrade = '2-B'
            ..beneficiary = 'محمد السريحي'
            ..notes = 'بدون جيوب جانبية'
            ..deferred = true;
      model.measurements.controllers['l1']?.text = '58';
      model.measurements.controllers['l5']?.text = '22';
      model.specs
        ..buttonType = 'عادي'
        ..neckType = 'كلاسيك'
        ..pocketOrWithout = 'بدون';
      model.pieces.add(
        TailoringPieceDraft(
          sanfNo: 4,
          sanfDno: 7,
          clothName: 'صوف إنجليزي',
          clothType: 'صيفي/1',
          colorNo: 2,
          colorText: 'كحلي',
          buttonNo: '3',
          price: 12500,
          hinsh: 2.5,
          yards: 3.25,
        ),
      );
      return model;
    }

    test('serialises and restores Arabic text, measures, specs and pieces', () {
      final model = sampleModel();
      final draft = TailoringLocalDraft(
        draftId: 'draft-1',
        savedAt: DateTime(2026, 12, 19, 10, 30),
        customerLabel: 'خالد سالم',
        billKind: 4,
        selectedModel: 0,
        header: {'ref_no': '123', 'details': 'عليكم فاتورة تفصيل آجلة'},
        customer: {
          'mode': 'existing',
          'option': const TailoringCustomerOption(
            custNo: 55,
            custName: 'خالد سالم',
            tel1: '777123456',
          ).toJson(),
        },
        models: [tailoringModelDraftToJson(model)],
        finance: {'paid': '1000'},
        piecePrices: {model.pieces.first.localId: 12500},
      );

      final decoded = TailoringLocalDraft.fromJson(draft.toJson());
      expect(decoded.draftId, 'draft-1');
      expect(decoded.customerLabel, 'خالد سالم');
      expect(decoded.billKind, 4);
      expect(decoded.header['details'], 'عليكم فاتورة تفصيل آجلة');
      expect(decoded.piecePrices, {model.pieces.first.localId: 12500});

      final restored = tailoringModelDraftFromJson(decoded.models.first);
      expect(restored.family, 3);
      expect(restored.tailorGrade, '2-B');
      expect(restored.beneficiary, 'محمد السريحي');
      expect(restored.deferred, isTrue);
      expect(restored.measurements.textOf('l1'), '58');
      expect(restored.measurements.textOf('l5'), '22');
      expect(restored.specs.buttonType, 'عادي');
      expect(restored.specs.pocketOrWithout, 'بدون');
      expect(restored.pieces, hasLength(1));
      final piece = restored.pieces.first;
      expect(piece.localId, model.pieces.first.localId);
      expect(piece.clothName, 'صوف إنجليزي');
      expect(piece.colorText, 'كحلي');
      expect(piece.buttonNo, '3');
      expect(piece.price, 12500);
      expect(piece.hinsh, 2.5);
      expect(piece.yards, 3.25);
    });

    test('rejects a draft with another schema version', () {
      expect(
        () => TailoringLocalDraft.fromJson({
          'schema_version': 0,
          'draft_id': 'x',
          'saved_at': DateTime(2026).toIso8601String(),
        }),
        throwsFormatException,
      );
    });
  });

  group('TailoringDraftStore', () {
    TailoringLocalDraft draft(String id, DateTime savedAt) =>
        TailoringLocalDraft(
          draftId: id,
          savedAt: savedAt,
          customerLabel: id,
          header: const {},
          customer: const {},
          models: const [],
          finance: const {},
        );

    test('saves, lists newest first and reads a draft back', () async {
      final store = TailoringDraftStore(_FakeDraftStorage());
      await store.save(draft('a', DateTime(2026, 12, 19, 9)));
      await store.save(draft('b', DateTime(2026, 12, 19, 10)));

      final index = await store.listIndex();
      expect(index.map((e) => e.draftId), ['b', 'a']);

      final latest = await store.readLatest();
      expect(latest?.draftId, 'b');
    });

    test('keeps at most five drafts and evicts the oldest', () async {
      final storage = _FakeDraftStorage();
      final store = TailoringDraftStore(storage);
      for (var i = 0; i < 6; i++) {
        await store.save(draft('d$i', DateTime(2026, 12, 19, 9 + i)));
      }

      final index = await store.listIndex();
      expect(index, hasLength(TailoringDraftStore.maxDrafts));
      expect(index.map((e) => e.draftId), isNot(contains('d0')));
      expect(storage.drafts.containsKey('d0'), isFalse);
    });

    test('deletes a draft and its index entry', () async {
      final store = TailoringDraftStore(_FakeDraftStorage());
      await store.save(draft('a', DateTime(2026, 12, 19, 9)));
      await store.delete('a');

      expect(await store.listIndex(), isEmpty);
      expect(await store.read('a'), isNull);
    });

    test('a corrupted draft is deleted silently and never crashes', () async {
      final storage = _FakeDraftStorage();
      final store = TailoringDraftStore(storage);
      await store.save(draft('a', DateTime(2026, 12, 19, 9)));
      storage.drafts['a'] = '{not json';

      expect(await store.read('a'), isNull);
      expect(storage.drafts.containsKey('a'), isFalse);
    });
  });
}
