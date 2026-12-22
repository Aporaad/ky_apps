import 'package:flutter/material.dart';

import '../../../core/constants/permission_codes.dart';

/// نوع محطة الإنتاج — يحدد شكل الطلب في المستودع
/// The station kind — decides the request shape in the repository.
enum ProductionSectionKind { approval, delivery, receipt, transfer, planned }

/// محطة واحدة في خط الإنتاج: هوية ثابتة + صلاحية عرض + صلاحية عملية
/// One production station: stable id, view grant and action grant.
///
/// السجل هو المصدر الوحيد للنافذة والاختصارات وبطاقة التفصيل؛ لا يُكرَّر عنوان أو
/// ترتيب في مكان آخر.
/// This registry is the only source for the picker, the shortcuts and the tailoring card.
class ProductionSection {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String viewCode;
  final String actionCode;
  final String actionLabel;
  final ProductionSectionKind kind;
  final bool available;

  const ProductionSection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.viewCode,
    required this.actionCode,
    required this.actionLabel,
    required this.kind,
    this.available = false,
  });

  bool get needsWorker =>
      kind == ProductionSectionKind.delivery || kind == ProductionSectionKind.receipt;

  /// استلام القص وحده يفلتر القائمة بالقصاص؛ التسليم يحتاج اختيار الوجهة فقط.
  /// Receipt alone filters the list by cutter; delivery only needs a destination.
  bool get filtersByWorker => kind == ProductionSectionKind.receipt;

  bool get needsDate => kind == ProductionSectionKind.receipt;
}

/// الأقسام الثمانية بترتيب النافذة. سبعة منفّذة، والتجهيز النهائي وحده معروض «قريباً».
/// The eight stations in picker order; seven are implemented, only final finishing says "soon".
const List<ProductionSection> productionSections = [
  ProductionSection(
    id: 'approval',
    title: 'اعتماد الطلبات',
    subtitle: 'طلبات جديدة بانتظار الاعتماد',
    icon: Icons.fact_check_outlined,
    viewCode: Perm.prodApprovalView,
    actionCode: Perm.prodApprovalApprove,
    actionLabel: 'اعتماد المحدد',
    kind: ProductionSectionKind.approval,
    available: true,
  ),
  ProductionSection(
    id: 'to_cut',
    title: 'التسليم إلى القص',
    subtitle: 'قطع معتمدة بانتظار قصّاص',
    icon: Icons.content_cut_rounded,
    viewCode: Perm.prodToCutView,
    actionCode: Perm.prodToCutDeliver,
    actionLabel: 'تسليم المحدد',
    kind: ProductionSectionKind.delivery,
    available: true,
  ),
  ProductionSection(
    id: 'from_cut',
    title: 'استلام من القص',
    subtitle: 'قطع عند القصاصين',
    icon: Icons.assignment_turned_in_outlined,
    viewCode: Perm.prodFromCutView,
    actionCode: Perm.prodFromCutReceive,
    actionLabel: 'استلام المحدد',
    kind: ProductionSectionKind.receipt,
    available: true,
  ),
  ProductionSection(
    id: 'cut_transfer',
    title: 'التحويل بين القصاصين',
    subtitle: 'نقل قطعة من قصّاص إلى آخر',
    icon: Icons.swap_horiz_rounded,
    viewCode: Perm.prodCutTransferView,
    actionCode: Perm.prodCutTransferTransfer,
    actionLabel: 'تحويل المحدد',
    kind: ProductionSectionKind.transfer,
    available: true,
  ),
  ProductionSection(
    id: 'to_tailor',
    title: 'التسليم إلى الخياطين',
    subtitle: 'قطع جاهزة للخياطة',
    icon: Icons.checkroom_rounded,
    viewCode: Perm.prodToTailorView,
    actionCode: Perm.prodToTailorDeliver,
    actionLabel: 'تسليم المحدد',
    kind: ProductionSectionKind.delivery,
    available: true,
  ),
  ProductionSection(
    id: 'from_tailor',
    title: 'استلام من الخياط',
    subtitle: 'قطع عند الخياطين',
    icon: Icons.assignment_return_outlined,
    viewCode: Perm.prodFromTailorView,
    actionCode: Perm.prodFromTailorReceive,
    actionLabel: 'استلام المحدد',
    kind: ProductionSectionKind.receipt,
    available: true,
  ),
  ProductionSection(
    id: 'tailor_transfer',
    title: 'التحويل بين الخياطين',
    subtitle: 'نقل قطعة من خياط إلى آخر',
    icon: Icons.swap_horizontal_circle_outlined,
    viewCode: Perm.prodTailorTransferView,
    actionCode: Perm.prodTailorTransferTransfer,
    actionLabel: 'تحويل المحدد',
    kind: ProductionSectionKind.transfer,
    available: true,
  ),
  ProductionSection(
    id: 'ready',
    title: 'التجهيز النهائي',
    subtitle: 'قطع مستلمة بانتظار الكي والتجهيز',
    icon: Icons.dry_cleaning_outlined,
    viewCode: Perm.prodReadyView,
    actionCode: Perm.prodReadyFinish,
    actionLabel: 'إنهاء التجهيز',
    kind: ProductionSectionKind.planned,
  ),
];

/// بحث قسم بمعرّفه
/// Look up a station by id.
ProductionSection? productionSectionById(String id) {
  for (final section in productionSections) {
    if (section.id == id) return section;
  }

  return null;
}
