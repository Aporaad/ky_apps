import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/finance_reference_model.dart';
import '../providers/finance_providers.dart';

Future<FinanceAccount?> showFinanceAccountPicker(BuildContext context) =>
    showModalBottomSheet<FinanceAccount>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      builder: (_) => const AccountPickerSheet(),
    );

class AccountPickerSheet extends ConsumerStatefulWidget {
  const AccountPickerSheet({super.key});
  @override
  ConsumerState<AccountPickerSheet> createState() => _AccountPickerSheetState();
}

class _AccountPickerSheetState extends ConsumerState<AccountPickerSheet> {
  final _controller = TextEditingController();
  Timer? _timer;
  String _query = '';
  bool _debouncing = false;

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _search(String value) {
    _timer?.cancel();
    setState(() => _debouncing = true);
    _timer = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {
        _query = value.trim();
        _debouncing = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // Stop watching old results immediately; auto-dispose cancels their HTTP request.
    final accounts =
        _debouncing
            ? const AsyncLoading<List<FinanceAccount>>()
            : ref.watch(financeAccountsProvider(_query));
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'اختيار الحساب',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    autofocus: true,
                    onChanged: _search,
                    decoration: const InputDecoration(
                      labelText: 'رقم الحساب أو اسمه',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: accounts.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error:
                    (error, _) => Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(error.toString(), textAlign: TextAlign.center),
                            TextButton(
                              onPressed:
                                  () => ref.invalidate(
                                    financeAccountsProvider(_query),
                                  ),
                              child: const Text('إعادة المحاولة'),
                            ),
                          ],
                        ),
                      ),
                    ),
                data:
                    (items) =>
                        items.isEmpty
                            ? const Center(child: Text('لا توجد حسابات مطابقة'))
                            : ListView.separated(
                              itemCount: items.length,
                              separatorBuilder:
                                  (_, _) => const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final account = items[index];
                                return ListTile(
                                  title: Text(account.accName, softWrap: true),
                                  subtitle: Text(
                                    '${account.accNo} · ${account.curName}',
                                    softWrap: true,
                                  ),
                                  onTap: () => Navigator.pop(context, account),
                                );
                              },
                            ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
