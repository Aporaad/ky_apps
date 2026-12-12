import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/worker_model.dart';
import 'workers_provider.dart';

/// القوائم المرجعية للتسعيرات تُحمّل مرة وتُشارك داخل ميزة العاملين.
/// Pricing lookups are fetched once and shared across the workers feature.
final workerPricingLookupsProvider = FutureProvider.family<Map<String, dynamic>, WorkerType>(
  (ref, type) => ref.read(workerRepositoryProvider).fetchPricingLookups(type),
);
