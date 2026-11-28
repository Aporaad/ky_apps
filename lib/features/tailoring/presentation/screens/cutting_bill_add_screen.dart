import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/permission_gate.dart';
import 'create_invoice_screen.dart';

/// غلاف إضافة فاتورة التفصيل — يستخدم نموذج الإنشاء الفعلي نفسه.
/// The cutting-bill add wrapper — it uses the same working creation form.
class CuttingBillAddScreen extends ConsumerWidget {
  const CuttingBillAddScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PermissionGate(
      code: Perm.tailoringCreate,
      hide: false,
      onDenied: const _NoCreateGrant(),
      child: const CreateInvoiceScreen(),
    );
  }
}

class _NoCreateGrant extends StatelessWidget {
  const _NoCreateGrant();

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
              'لا تملك صلاحية إضافة فواتير التفصيل',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
