import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/storage/tailoring_draft_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_local_draft.dart';
import '../widgets/create/multi_invoice_rail.dart';
import 'create_invoice_screen.dart';

/// الحد الأقصى للنوافذ المتزامنة — يحمي ذاكرة الأجهزة الضعيفة.
/// The max concurrent creation windows — protects low-end devices' memory.
const int kMaxInvoiceWindows = 5;

/// باني نافذة واحدة داخل المضيف — يُستبدل في الاختبارات بنافذة وهمية بلا شبكة.
/// One window's builder inside the host — replaced in tests with a network-free stub.
typedef InvoiceWindowBuilder =
    Widget Function(
      InvoiceSession session,
      VoidCallback onFinished,
      ValueChanged<bool> onDirty,
      ValueChanged<String> onCustomerNamed,
      bool Function() onSaveRequested,
      VoidCallback onSaveFinished,
    );

/// جلسة إنشاء فاتورة — هوية عرض داخلية للنافذة داخل المضيف فقط،
/// ولا تُرسل إلى الـAPI ولا تدخل في أي حساب لأرقام أو معرّفات.
/// One creation session — an internal display identity inside the host only,
/// never sent to the API and never part of any number or id calculation.
class InvoiceSession {
  /// معرّف داخلي للفهرسة داخل المضيف / internal id for indexing inside the host.
  final String id;

  /// تسمية العرض: «فاتورة N» ثم اسم العميل بعد اختياره.
  /// The display label: "فاتورة N", then the customer's name once picked.
  String label;

  /// تعديلات غير محفوظة — تُرفع من الشاشة عبر `onDirtyChanged`.
  /// Unsaved changes — raised by the window through `onDirtyChanged`.
  bool dirty;

  /// وقت فتح الجلسة / when the session was opened.
  final DateTime openedAt;

  /// معرّف مسودة هذه النافذة المحلية — ثابت عمر النافذة كلها، لا يتبع `w$_counter`.
  /// This window's local draft id — fixed for the window's life, never `w$_counter`.
  final String draftId;

  /// هل تسترجع هذه النافذة أجدد مسودة محفوظة عند البناء؟ (النافذة الأولى وحدها)
  /// Does this window restore the newest stored draft when built? (first window only)
  final bool restoreLatestDraft;

  InvoiceSession({
    required this.id,
    required this.label,
    String? draftId,
    this.restoreLatestDraft = false,
  }) : dirty = false,
       draftId = draftId ?? generateTailoringClientRequestId(),
       openedAt = DateTime.now();
}

/// مضيف الإنشاء المتعدد — يحتفظ بعدة نوافذ إنشاء فاتورة تفصيل حيّة في نفس الوقت،
/// مع شريط جانبي صغير في جهة اليمين للتنقل بينها، وزر عائم يفتحه ويغلقه.
/// The multi-window creation host — keeps several cutting-bill creation windows alive
/// at once, with a small right-side rail to switch between them and a floating
/// toggle that opens and closes it.
///
/// ── كل نافذة نسخة كاملة مستقلة من [CreateInvoiceScreen] داخل `IndexedStack`:
///    حالتها وحقولها وموديلاتها وCancelToken الخاص بها لا تتشارك مع غيرها،
///    والتبديل بين النوافذ لا يهدم أيًّا منها فلا تُفقد بيانات (عزل بالبنية).
/// ── Every window is a full independent [CreateInvoiceScreen] inside an
///    `IndexedStack`: its state, fields, models and CancelToken are never shared,
///    and switching never tears a window down so no data is lost (structural isolation).
class MultiInvoiceHostScreen extends StatefulWidget {
  /// باني النافذة — الافتراضي شاشة الإنشاء الحقيقية، ويُستبدل في الاختبارات فقط.
  /// The window builder — defaults to the real creation screen, replaced in tests only.
  final InvoiceWindowBuilder? windowBuilder;

  const MultiInvoiceHostScreen({super.key, this.windowBuilder});

  @override
  State<MultiInvoiceHostScreen> createState() => _MultiInvoiceHostScreenState();
}

class _MultiInvoiceHostScreenState extends State<MultiInvoiceHostScreen> {
  final List<InvoiceSession> _sessions = [];

  /// مخزن المسودات — يُستخدم لحذف مسودة نافذة عند إغلاقها دون حفظ، ولقائمة المسودات.
  /// The draft store — deletes a window's draft on a discard-close, and backs the list.
  final TailoringDraftStore _draftStore = TailoringDraftStore();

  /// خانات ثابتة للمكدس؛ لا نحذف خانة وسطية حتى لا تنزاح الشاشات تحت أغلفة
  /// IndexedStack الداخلية وتُهدم حالتها. الخانات الفارغة يعاد استخدامها.
  /// Stable stack slots: never remove a middle slot, preventing children from
  /// shifting under IndexedStack's internal wrappers and losing their state.
  final List<InvoiceSession?> _windowSlots = [];

  /// عدّاد التسميات والمعرّفات الداخلية — تصاعدي فلا يتكرر معرّف جلسة أبدًا.
  /// The label/internal-id counter — monotonic so a session id never repeats.
  int _counter = 0;

  int _active = 0;
  bool _railOpen = false;
  String? _savingSessionId;

  /// مسار المضيف نفسه — لإغلاقه حتى عند وجود مسار فوقه (عرض الفاتورة بعد الحفظ).
  /// The host's own route — closed correctly even when a route sits above it (the
  /// bill view pushed after saving).
  ModalRoute<dynamic>? _hostRoute;

  @override
  void initState() {
    super.initState();
    // كل المسودات المحفوظة تُفتح كنوافذ مباشرة عند فتح الواجهة — بلا زر مسودات.
    // Every saved draft opens as a window on entry — no drafts button.
    _addSession();
    unawaited(_openSavedDrafts());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _hostRoute = ModalRoute.of(context);
    });
  }

  /// فتح نافذة لكل مسودة محفوظة (الأجدد أولاً) عند فتح الواجهة.
  /// Open one window per saved draft (newest first) when the UI opens.
  Future<void> _openSavedDrafts() async {
    List<TailoringDraftIndexEntry> entries;
    try {
      entries = await _draftStore.listIndex();
    } catch (_) {
      entries = const [];
    }
    if (!mounted || entries.isEmpty) return;

    entries.sort((a, b) => b.savedAt.compareTo(a.savedAt));

    // إن لم يكفِ المتسع لكل المسودات تُزال نافذة البداية الفارغة (بلا بيانات).
    // When there is no room for every draft, the empty opening window is dropped.
    final drop = _sessions.length - (kMaxInvoiceWindows - entries.length);
    if (drop > 0) {
      setState(() {
        for (var i = 0; i < drop && _sessions.isNotEmpty; i++) {
          final session = _sessions.removeLast();
          final slot = _windowSlots.indexWhere((s) => s?.id == session.id);
          if (slot >= 0) _windowSlots[slot] = null;
        }
        if (_sessions.isEmpty) _active = 0;
      });
    }

    for (final entry in entries) {
      if (_sessions.length >= kMaxInvoiceWindows) break;
      _addSession(draftId: entry.draftId, label: entry.customerLabel);
    }
    // تبدأ الواجهة على أحدث مسودة — لا على النافذة الفارغة.
    // The UI starts on the newest draft — not on the empty window.
    if (mounted) setState(() => _active = 0);
  }

  bool get _anyDirty => _sessions.any((s) => s.dirty);

  int get _activeSlot {
    if (_sessions.isEmpty) return 0;
    final activeId = _sessions[_active].id;
    final slot = _windowSlots.indexWhere(
      (session) => session?.id == activeId,
    );
    return slot < 0 ? 0 : slot;
  }

  /// فتح نافذة إنشاء جديدة — مع سقف يمنع استهلاك الذاكرة بلا حد.
  /// Open a new creation window — with a cap that prevents unbounded memory use.
  void _addSession({
    String? draftId,
    bool restoreLatest = false,
    String? label,
  }) {
    if (_sessions.length >= kMaxInvoiceWindows) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'أقصى عدد للنوافذ المفتوحة هو $kMaxInvoiceWindows — أغلق نافذة أولاً',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    _counter++;
    final picked = label?.trim() ?? '';
    final session = InvoiceSession(
      id: 'w$_counter',
      label: picked.isEmpty ? 'فاتورة $_counter' : picked,
      draftId: draftId,
      restoreLatestDraft: restoreLatest,
    );
    final freeSlot = _windowSlots.indexWhere((slot) => slot == null);
    setState(() {
      if (freeSlot < 0) {
        _windowSlots.add(session);
      } else {
        _windowSlots[freeSlot] = session;
      }
      _sessions.add(session);
      _active = _sessions.length - 1;
    });
  }

  /// اختيار المستخدم عند إغلاق نافذة فيها تعديلات: 0 إلغاء، 1 إغلاق والمسودة محفوظة،
  /// 2 إغلاق وحذف المسودة.
  /// The choice when closing a dirty window: 0 cancel, 1 close keeping the draft,
  /// 2 close and delete the draft.
  Future<int?> _askCloseWindow(String label) {
    return showDialog<int>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('إغلاق النافذة؟'),
            content: Text(
              '«$label» فيها تعديلات غير محفوظة — تبقى محفوظة كمسودة عند الإغلاق.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(0),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(2),
                child: const Text('إغلاق دون حفظ'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(1),
                child: const Text('إغلاق'),
              ),
            ],
          ),
    );
  }

  /// إغلاق نافذة — مع تأكيد إن كانت تحمل تعديلات غير محفوظة.
  /// Close one window — with a confirmation when it holds unsaved changes.
  Future<void> _closeSession(String id, {required bool confirm}) async {
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index < 0) return;

    if (confirm && _sessions[index].dirty) {
      final choice = await _askCloseWindow(_sessions[index].label);
      if (choice == null || choice == 0 || !mounted) return;
      if (choice == 2) await _draftStore.delete(_sessions[index].draftId);
    }

    final wasLast = _sessions.length == 1;
    final slot = _windowSlots.indexWhere((session) => session?.id == id);
    setState(() {
      if (slot >= 0) _windowSlots[slot] = null;
      _sessions.removeAt(index);
      if (_sessions.isEmpty) return;
      if (_active == index) {
        _active = index < _sessions.length ? index : _sessions.length - 1;
      } else if (index < _active) {
        _active--;
      }
    });
    if (wasLast) _exitHost();
  }

  /// الخروج من المضيف — يُزال مساره من المكدس بدل pop الأعمى حتى لا يُغلق مسار
  /// عُرض فوقه (شاشة عرض الفاتورة بعد الحفظ تبقى مرئية).
  /// Leaving the host — its route is removed from the stack instead of a blind pop,
  /// so a route pushed above it (the bill view after saving) is never closed.
  void _exitHost() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final route = _hostRoute;
    if (route == null || route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  /// علم التعديل من نافذة واحدة — يظهر نقطة تحذير في الشريط ولا يمس غيرها.
  /// The dirty flag from one window — shows a warning dot in the rail, touches nothing else.
  void _setSessionDirty(String id, bool dirty) {
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index < 0 || _sessions[index].dirty == dirty) return;
    setState(() => _sessions[index].dirty = dirty);
  }

  /// تسمية النافذة باسم عميلها المختار.
  /// Naming the window after its picked customer.
  void _nameSession(String id, String name) {
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index < 0 || name.isEmpty) return;
    setState(() => _sessions[index].label = name);
  }

  /// يحجز طلب حفظ واحداً فقط عبر كل النوافذ لتفادي سباق المفاتيح في قاعدة البيانات.
  /// Allows only one save request across windows to avoid database key races.
  bool _requestSave(String id) {
    final owner = _savingSessionId;
    if (owner != null && owner != id) {
      final ownerIndex = _sessions.indexWhere((session) => session.id == owner);
      final label =
          ownerIndex < 0 ? 'فاتورة أخرى' : _sessions[ownerIndex].label;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('بانتظار اكتمال حفظ $label')));
      return false;
    }
    _savingSessionId = id;
    return true;
  }

  void _releaseSave(String id) {
    if (_savingSessionId == id) _savingSessionId = null;
  }

  Widget _buildDefaultWindow(
    InvoiceSession session,
    VoidCallback onFinished,
    ValueChanged<bool> onDirty,
    ValueChanged<String> onCustomerNamed,
    bool Function() onSaveRequested,
    VoidCallback onSaveFinished,
  ) {
    return CreateInvoiceScreen(
      key: ValueKey<String>(session.id),
      draftId: session.draftId,
      restoreLatestDraft: session.restoreLatestDraft,
      onSessionFinished: onFinished,
      onDirtyChanged: onDirty,
      onCustomerNamed: onCustomerNamed,
      onSaveRequested: onSaveRequested,
      onSaveFinished: onSaveFinished,
    );
  }

  Widget _buildWindow(InvoiceSession session) {
    final builder = widget.windowBuilder ?? _buildDefaultWindow;
    return KeyedSubtree(
      key: ValueKey<String>('window-${session.id}'),
      child: builder(
        session,
        () => _closeSession(session.id, confirm: false),
        (dirty) => _setSessionDirty(session.id, dirty),
        (name) => _nameSession(session.id, name),
        () => _requestSave(session.id),
        () => _releaseSave(session.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final railWidth = _railOpen ? 200.0 : (narrow ? 0.0 : 52.0);
    // على الشاشات الضيقة يُفتح الشريط فوق المحتوى بدل دفعه — لا فيضان ولا ضغط.
    // On narrow screens the open rail overlays the content instead of pushing it —
    // no overflow and no squeeze.
    final overlay = narrow && _railOpen;

    return PopScope(
      canPop: !_anyDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_anyDirty) return;
        final choice = await showDialog<int>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: const Text('إغلاق جميع النوافذ؟'),
                content: const Text(
                  'بعض النوافذ فيها تعديلات غير محفوظة — تبقى محفوظة كمسودات عند الخروج.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(0),
                    child: const Text('إلغاء'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(2),
                    child: const Text('خروج دون حفظ'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(1),
                    child: const Text('حفظ كمسودات وخروج'),
                  ),
                ],
              ),
        );
        if (choice == null || choice == 0 || !context.mounted) return;
        if (choice == 2) {
          for (final session in _sessions) {
            await _draftStore.delete(session.draftId);
          }
        }
        if (context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              top: 0,
              bottom: 0,
              left: 0,
              right: overlay ? 0 : railWidth,
              child: IndexedStack(
                index: _activeSlot,
                children: [
                  for (final session in _windowSlots)
                    if (session == null)
                      const SizedBox.shrink()
                    else
                      _buildWindow(session),
                ],
              ),
            ),
            if (railWidth > 0)
              Positioned(
                top: 0,
                bottom: 0,
                right: 0,
                width: railWidth,
                child: MultiInvoiceRail(
                  sessions: [
                    for (final s in _sessions)
                      (id: s.id, label: s.label, dirty: s.dirty),
                  ],
                  activeIndex: _active,
                  open: _railOpen,
                  onSelect: (index) => setState(() => _active = index),
                  onClose: (id) => _closeSession(id, confirm: true),
                  onAdd: _addSession,
                ),
              ),
            Positioned(
              top: 0,
              bottom: 0,
              right: railWidth > 0 ? railWidth - 8 : 4,
              child: SizedBox(
                width: 36,
                child: Center(
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: FilledButton(
                      key: const Key('rail-toggle'),
                      onPressed: () => setState(() => _railOpen = !_railOpen),
                      style: FilledButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: AppColors.primary,
                        shape: const CircleBorder(),
                        elevation: 8,
                      ),
                      child: Icon(
                        _railOpen
                            ? Icons.keyboard_double_arrow_right_rounded
                            : Icons.keyboard_double_arrow_left_rounded,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
