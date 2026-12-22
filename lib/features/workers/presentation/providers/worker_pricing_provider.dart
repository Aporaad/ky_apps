import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/worker_model.dart';
import '../../data/models/worker_pricing_model.dart';
import '../../data/repositories/worker_repository.dart';
import 'workers_provider.dart';

enum PricingMutationType { create, update, delete }

class PricingMutation {
  final PricingMutationType type;
  final WorkerPricingModel pricing;

  const PricingMutation(this.type, this.pricing);
}

class WorkerPricingState {
  final List<WorkerPricingModel> rows;
  final List<PricingMutation> pending;
  final bool isLoading;
  final String? error;
  final int nextSeq;

  const WorkerPricingState({
    this.rows = const [],
    this.pending = const [],
    this.isLoading = false,
    this.error,
    this.nextSeq = 1,
  });

  int get pendingCount => pending.length;

  List<WorkerPricingModel> get visibleRows {
    final result = [...rows];
    for (final mutation in pending) {
      final index = result.indexWhere((row) => row.seq == mutation.pricing.seq);
      switch (mutation.type) {
        case PricingMutationType.create:
          if (index < 0) result.add(mutation.pricing);
        case PricingMutationType.update:
          if (index >= 0) result[index] = mutation.pricing;
        case PricingMutationType.delete:
          if (index >= 0) result.removeAt(index);
      }
    }
    result.sort((a, b) => a.seq.compareTo(b.seq));
    return result;
  }

  WorkerPricingState copyWith({
    List<WorkerPricingModel>? rows,
    List<PricingMutation>? pending,
    bool? isLoading,
    String? error,
    bool clearError = false,
    int? nextSeq,
  }) => WorkerPricingState(
        rows: rows ?? this.rows,
        pending: pending ?? this.pending,
        isLoading: isLoading ?? this.isLoading,
        error: clearError ? null : error ?? this.error,
        nextSeq: nextSeq ?? this.nextSeq,
      );
}

/// تسعيرات العامل: التغييرات محلية حتى يحفظ نموذج العامل بنجاح.
/// Worker pricing: mutations stay local until the worker form has saved successfully.
class WorkerPricingNotifier extends Notifier<WorkerPricingState> {
  WorkerPricingNotifier(this.key);

  final (WorkerType, int?) key;
  CancelToken? _cancelToken;
  int? _workerId;
  WorkerType get _type => key.$1;
  WorkerRepository get _repository => ref.read(workerRepositoryProvider);

  @override
  WorkerPricingState build() {
    _workerId = key.$2 == 0 ? null : key.$2;
    ref.onDispose(() => _cancelToken?.cancel('pricing screen disposed'));
    if (_workerId != null) Future.microtask(load);
    return WorkerPricingState(isLoading: _workerId != null);
  }

  Future<void> load() async {
    final id = _workerId;
    if (id == null) return;
    _cancelToken?.cancel('superseded pricing load');
    final token = CancelToken();
    _cancelToken = token;
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final result = await _repository.fetchPricing(_type, id, cancelToken: token);
      if (token.isCancelled) return;
      state = state.copyWith(rows: result.rows, nextSeq: result.nextSeq, isLoading: false, clearError: true);
    } catch (error) {
      if (error is DioException && CancelToken.isCancel(error)) return;
      state = state.copyWith(isLoading: false, error: 'تعذر تحميل التسعيرات: $error');
    }
  }

  void bindWorker(int workerId) {
    if (_workerId == workerId) return;
    _workerId = workerId;
    load();
  }

  int get suggestedSeq => state.nextSeq + state.pending.where((entry) => entry.type == PricingMutationType.create).length;

  void stageCreate(WorkerPricingModel pricing) {
    state = state.copyWith(pending: [...state.pending, PricingMutation(PricingMutationType.create, pricing)], clearError: true);
  }

  void stageUpdate(WorkerPricingModel pricing) {
    final pending = [...state.pending];
    final index = pending.indexWhere((entry) => entry.pricing.seq == pricing.seq);
    if (index >= 0 && pending[index].type == PricingMutationType.create) {
      pending[index] = PricingMutation(PricingMutationType.create, pricing);
    } else if (index >= 0) {
      pending[index] = PricingMutation(PricingMutationType.update, pricing);
    } else {
      pending.add(PricingMutation(PricingMutationType.update, pricing));
    }
    state = state.copyWith(pending: pending, clearError: true);
  }

  void stageDelete(WorkerPricingModel pricing) {
    final pending = [...state.pending];
    final index = pending.indexWhere((entry) => entry.pricing.seq == pricing.seq);
    if (index >= 0 && pending[index].type == PricingMutationType.create) {
      pending.removeAt(index);
    } else {
      if (index >= 0) pending.removeAt(index);
      pending.add(PricingMutation(PricingMutationType.delete, pricing));
    }
    state = state.copyWith(pending: pending, clearError: true);
  }

  /// يثبت كل تغيير بالترتيب؛ يعيد وصف أول فشل ويُبقي هذا وما بعده للمحاولة.
  /// Commits in order; returns the first failure and retains it and all later changes for retry.
  Future<String?> commitPending() async {
    final workerId = _workerId;
    if (workerId == null) return 'تعذر ربط التسعيرات بالعامل بعد الحفظ';
    while (state.pending.isNotEmpty) {
      final mutation = state.pending.first;
      final result = switch (mutation.type) {
        PricingMutationType.create => await _repository.createPricing(_type, workerId, mutation.pricing),
        PricingMutationType.update => await _repository.updatePricing(_type, workerId, mutation.pricing),
        PricingMutationType.delete => await _repository.deletePricing(_type, workerId, mutation.pricing.seq),
      };
      if (!result.success) {
        return 'حُفظ العامل، لكن فشل حفظ التسعيرة رقم ${mutation.pricing.seq}: ${result.message}';
      }
      state = state.copyWith(pending: state.pending.skip(1).toList());
    }
    await load();
    return null;
  }
}

final workerPricingProvider = NotifierProvider.family<WorkerPricingNotifier, WorkerPricingState, (WorkerType, int?)>(
  WorkerPricingNotifier.new,
);
