import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../tailoring/presentation/widgets/create/multi_invoice_rail.dart';
import 'worker_withdrawal_form_screen.dart';

const int kMaxWorkerWithdrawalWindows = 5;

class _WithdrawalSession {
  final String id;
  String label;
  bool dirty;
  _WithdrawalSession({required this.id, required this.label}) : dirty = false;
}

/// مضيف إنشاء المسحوبات: كل نافذة نموذج كاملة مستقلة، والشريط الجانبي يميناً.
class WorkerWithdrawalHostScreen extends StatefulWidget {
  const WorkerWithdrawalHostScreen({super.key});

  @override
  State<WorkerWithdrawalHostScreen> createState() => _WorkerWithdrawalHostScreenState();
}

class _WorkerWithdrawalHostScreenState extends State<WorkerWithdrawalHostScreen> {
  final _sessions = <_WithdrawalSession>[];
  final List<_WithdrawalSession?> _slots = [];
  final _saving = ValueNotifier<bool>(false);
  int _counter = 0;
  int _active = 0;
  bool _railOpen = false;
  bool _railVisible = false;

  @override
  void initState() {
    super.initState();
    _addSession();
  }

  bool get _anyDirty => _sessions.any((s) => s.dirty);

  int get _activeSlot {
    if (_sessions.isEmpty) return 0;
    final id = _sessions[_active].id;
    final slot = _slots.indexWhere((s) => s?.id == id);
    return slot < 0 ? 0 : slot;
  }

  void _addSession() {
    if (_sessions.length >= kMaxWorkerWithdrawalWindows) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أقصى عدد للنوافذ المفتوحة هو 5'), backgroundColor: AppColors.error),
      );
      return;
    }
    final session = _WithdrawalSession(id: 'worker-${++_counter}', label: 'مسحوبة $_counter');
    final free = _slots.indexWhere((s) => s == null);
    setState(() {
      if (free < 0) {
        _slots.add(session);
      } else {
        _slots[free] = session;
      }
      _sessions.add(session);
      _active = _sessions.length - 1;
    });
  }

  Future<void> _closeSession(String id, {required bool confirm}) async {
    final index = _sessions.indexWhere((s) => s.id == id);
    if (index < 0) return;
    if (confirm && _sessions[index].dirty) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('إغلاق النافذة؟'),
          content: Text('«${_sessions[index].label}» فيها تعديلات غير محفوظة.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('إغلاق')),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    final slot = _slots.indexWhere((s) => s?.id == id);
    final wasLast = _sessions.length == 1;
    setState(() {
      if (slot >= 0) _slots[slot] = null;
      _sessions.removeAt(index);
      if (_sessions.isNotEmpty) {
        if (_active == index) _active = index < _sessions.length ? index : _sessions.length - 1;
        if (index < _active) _active--;
      }
    });
    if (wasLast && mounted) Navigator.pop(context, true);
  }

  @override
  void dispose() {
    _saving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final railVisible = !narrow || _railVisible;
    final railWidth = !railVisible ? 0.0 : (_railOpen ? 200.0 : 52.0);
    final overlay = narrow && railVisible && _railOpen;
    return PopScope(
      canPop: !_anyDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_anyDirty || !mounted) return;
        final leave = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('إغلاق جميع النوافذ؟'),
            content: const Text('توجد تعديلات غير محفوظة وستُفقد عند الخروج.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('خروج')),
            ],
          ),
        );
        if (leave == true && context.mounted) Navigator.pop(context);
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
                  for (final session in _slots)
                    if (session == null)
                      const SizedBox.shrink()
                    else
                      WorkerWithdrawalFormScreen(
                        key: ValueKey(session.id),
                        sharedSaving: _saving,
                        onFinished: () => _closeSession(session.id, confirm: false),
                        onDirtyChanged: (dirty) => setState(() => session.dirty = dirty),
                      ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              right: 0,
              width: railWidth,
              child: MultiInvoiceRail(
                sessions: [for (final s in _sessions) (id: s.id, label: s.label, dirty: s.dirty)],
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
              right: railVisible ? railWidth - 8 : -8,
              child: Center(
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: FilledButton(
                    key: const Key('worker-rail-toggle'),
                    onPressed: () => setState(() {
                      if (narrow) {
                        _railVisible = !_railVisible;
                        if (!_railVisible) _railOpen = false;
                      } else {
                        _railOpen = !_railOpen;
                      }
                    }),
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero, backgroundColor: AppColors.primary, shape: const CircleBorder(), elevation: 8),
                    child: Icon(
                      narrow && !railVisible
                          ? Icons.keyboard_double_arrow_left_rounded
                          : (_railOpen ? Icons.keyboard_double_arrow_right_rounded : Icons.keyboard_double_arrow_left_rounded),
                      size: 22,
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
