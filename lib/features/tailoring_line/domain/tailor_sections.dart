import 'package:flutter/material.dart';

import '../../../core/constants/permission_codes.dart';

/// نوع محطة خط الخياطين — يحدد شكل الطلب في المستودع
/// The tailor-line station kind — decides the request shape in the repository.
enum TailorSectionKind { delivery, receipt, transfer }

/// محطة واحدة في خط الخياطين: هوية ثابتة + صلاحية عرض + صلاحية عملية
/// One tailor-line station: stable id, view grant and action grant.
class TailorSection {
  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String viewCode;
  final String actionCode;
  final String actionLabel;
  final TailorSectionKind kind;
  final bool available;

  const TailorSection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.viewCode,
    required this.actionCode,
    required this.actionLabel,
    required this.kind,
    this.available = true,
  });

  bool get needsWorker =>
      kind == TailorSectionKind.delivery || kind == TailorSectionKind.receipt;

  bool get filtersByWorker => kind == TailorSectionKind.receipt;

  bool get needsDate => kind == TailorSectionKind.receipt;
}

/// المحطات الثلاث: التسليم إلى الخياط، الاستلام من الخياط، التحويل بين الخياطين.
/// The three stations: deliver to tailor, receive from tailor, transfer between tailors.
const List<TailorSection> tailorSections = [
  TailorSection(
    id: 'to_tailor',
    title: 'التسليم إلى الخياط',
    subtitle: 'قطع جاهزة للخياطة',
    icon: Icons.content_cut_rounded,
    viewCode: Perm.prodToTailorView,
    actionCode: Perm.prodToTailorDeliver,
    actionLabel: 'تسليم المحدد',
    kind: TailorSectionKind.delivery,
  ),
  TailorSection(
    id: 'from_tailor',
    title: 'استلام من الخياط',
    subtitle: 'قطع عند الخياطين',
    icon: Icons.assignment_turned_in_outlined,
    viewCode: Perm.prodFromTailorView,
    actionCode: Perm.prodFromTailorReceive,
    actionLabel: 'استلام المحدد',
    kind: TailorSectionKind.receipt,
  ),
  TailorSection(
    id: 'tailor_transfer',
    title: 'التحويل بين الخياطين',
    subtitle: 'نقل قطعة من خياط إلى آخر',
    icon: Icons.swap_horizontal_circle_outlined,
    viewCode: Perm.prodTailorTransferView,
    actionCode: Perm.prodTailorTransferTransfer,
    actionLabel: 'تحويل المحدد',
    kind: TailorSectionKind.transfer,
  ),
];

/// بحث قسم بمعرّفه
/// Look up a station by id.
TailorSection? tailorSectionById(String id) {
  for (final section in tailorSections) {
    if (section.id == id) return section;
  }

  return null;
}
