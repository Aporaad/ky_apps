import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../data/models/tailoring_edit_models.dart';
import 'create_invoice_screen.dart';

/// غلاف تعديل الفاتورة — يستخدم نموذج الإنشاء نفسه بلا واجهة موازية.
/// The invoice-edit wrapper — it reuses the creation form without a parallel UI.
class CuttingBillEditScreen extends ConsumerWidget {
  /// هوية الفاتورة المركّبة (رقم، سنة).
  /// The composite bill identity (number, year).
  final CuttingBillKey billKey;

  const CuttingBillEditScreen({super.key, required this.billKey});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PermissionGate(
      code: Perm.tailoringUpdate,
      hide: false,
      onDenied: const _NoEditGrant(),
      child: CreateInvoiceScreen(
        mode: TailoringInvoiceMode.edit,
        billKey: billKey,
      ),
    );
  }
}

/// منع صريح: الشاشة كلها ضمن صلاحية `tailoring.update`.
/// An explicit denial: the whole screen sits inside `tailoring.update`.
class _NoEditGrant extends StatelessWidget {
  const _NoEditGrant();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 48,
              color: AppColors.textMuted,
            ),
            SizedBox(height: 12),
            Text(
              'لا تملك صلاحية تعديل فواتير التفصيل',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'راجع مدير النظام لمنحك صلاحية «تعديل فاتورة التفصيل»',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
