import 'package:flutter/material.dart';

import '../../domain/tailor_sections.dart';
import 'tailor_delivery_screen.dart';
import 'tailor_receipt_screen.dart';
import 'tailor_transfer_screen.dart';

/// القالب المتحول لمحطات خط الخياطين — يوجّه حسب معرّف القسم.
/// The switch template for tailor stations — routes by the station id.
class TailorSectionScreen extends StatelessWidget {
  final TailorSection section;

  const TailorSectionScreen({super.key, required this.section});

  @override
  Widget build(BuildContext context) {
    if (section.id == 'to_tailor') return const TailorDeliveryScreen();
    if (section.id == 'from_tailor') return const TailorReceiptScreen();
    if (section.id == 'tailor_transfer') return const TailorTransferScreen();
    return const TailorDeliveryScreen();
  }
}
