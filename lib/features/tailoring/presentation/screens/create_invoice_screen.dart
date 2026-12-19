// ignore_for_file: unnecessary_null_comparison

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/permission_codes.dart';
import '../../../../core/printing/services/thermal_print_service.dart';
import '../../../../core/printing/services/thermal_printer_store.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/report_letterhead_info.dart';
import '../../../../core/widgets/permission_gate.dart';
import '../../../auth/presentation/providers/auth_notifier.dart';
import '../../data/models/cutting_bill_summary_model.dart';
import '../../../../core/storage/tailoring_draft_store.dart';
import '../../data/models/tailoring_create_models.dart';
import '../../data/models/tailoring_local_draft.dart';
import '../../data/models/tailoring_edit_models.dart';
import '../../data/models/tailoring_parse.dart';
import '../../data/repositories/tailoring_create_repository.dart';
import '../providers/tailoring_create_providers.dart';
import '../providers/tailoring_providers.dart';
import '../utils/cutting_bill_thermal_receipt_pdf_builder.dart';
import '../widgets/create/tailoring_centered_dialog.dart';
import '../widgets/tailoring_section_card.dart';
import '../../../app_config/presentation/providers/app_config_notifier.dart';
import '../../../customers/presentation/screens/customer_statement_screen.dart';
import '../../../finance/data/models/finance_document_key.dart';
import '../../../finance/presentation/screens/entry_view_screen.dart';
import '../../../production_line/presentation/screens/approval/approval_pieces_dialog.dart';
import 'cutting_bill_view_screen.dart';


part 'create_invoice_form.dart';
part 'tailoring_customer_dialogs.dart';
part 'tailoring_model_dialogs.dart';
part 'tailoring_fabric_dialogs.dart';
