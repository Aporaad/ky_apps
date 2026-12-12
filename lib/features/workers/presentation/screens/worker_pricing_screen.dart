import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/worker_model.dart';
import '../providers/worker_pricing_provider.dart';
import '../widgets/worker_pricing_tab.dart';

/// شاشة إدارة تسعيرات العامل من قائمة القصاصين أو الخياطين.
/// Editable pricing screen opened from the cutter or tailor list.
class WorkerPricingScreen extends ConsumerStatefulWidget {
  const WorkerPricingScreen({required this.worker, super.key});

  final WorkerModel worker;

  @override
  ConsumerState<WorkerPricingScreen> createState() =>
      _WorkerPricingScreenState();
}

class _WorkerPricingScreenState extends ConsumerState<WorkerPricingScreen> {
  bool _saving = false;

  (WorkerType, int?) get _key => (widget.worker.type, widget.worker.id);

  Future<void> _savePending() async {
    if (_saving) return;
    setState(() => _saving = true);
    final failure = await ref
        .read(workerPricingProvider(_key).notifier)
        .commitPending();
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(failure ?? 'تم حفظ تغييرات التسعيرات'),
        backgroundColor: failure == null ? AppColors.success : AppColors.error,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pricingState = ref.watch(workerPricingProvider(_key));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('تسعيرات ${widget.worker.type.label}: ${widget.worker.name}'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        actions: [
          if (pricingState.pendingCount > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: TextButton.icon(
                onPressed: _saving ? null : _savePending,
                icon: _saving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined, size: 18),
                label: Text('حفظ (${pricingState.pendingCount})'),
              ),
            ),
        ],
      ),
      body: WorkerPricingTab(
        workerType: widget.worker.type,
        workerId: widget.worker.id,
      ),
    );
  }
}
