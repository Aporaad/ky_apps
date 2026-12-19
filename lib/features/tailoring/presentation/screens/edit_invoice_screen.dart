import 'package:flutter/material.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_edit_models.dart';

import '../../data/models/cutting_bill_summary_model.dart';
import 'create_invoice_screen.dart';

/// Dedicated tailoring-invoice edit entry point using the shared form components.
class EditInvoiceScreen extends StatelessWidget {
  final CuttingBillKey billKey;
  final bool approvalMode;
  final int? approvalOhid;
  final int? approvalModelSeq;
  final int? approvalPieceSeq1;

  const EditInvoiceScreen({
    super.key,
    required this.billKey,
    this.approvalMode = false,
    this.approvalOhid,
    this.approvalModelSeq,
    this.approvalPieceSeq1,
  });

  @override
  Widget build(BuildContext context) => CreateInvoiceScreen(
    mode: TailoringInvoiceMode.edit,
    billKey: billKey,
    approvalMode: approvalMode,
    approvalOhid: approvalOhid,
    approvalModelSeq: approvalModelSeq,
    approvalPieceSeq1: approvalPieceSeq1,
  );
}
