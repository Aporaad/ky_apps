import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/custody_account_model.dart';
import 'admin_users_provider.dart';

/// قائمة حسابات العهد تُقرأ عند فتح المنتقي وتُحرّر بعده.
/// Custody accounts are loaded when the picker opens and released afterwards.
final custodyAccountsProvider =
    FutureProvider.autoDispose<List<CustodyAccountModel>>((ref) async {
  final repository = ref.watch(adminUserRepositoryProvider);

  return repository.fetchCustodyAccounts(cancelToken: CancelToken());
});
