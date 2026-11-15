// TEMP VERIFIER: يبني بطاقة العينة إلى build/card.pdf ليُقارن ملفنا بملف الأصل رقماً برقم.
// Not part of the suite — deleted once the layout is proven.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_detail_model.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('dump the sample card for geometry comparison', () async {
    final detail = CuttingBillDetail.fromJson(<String, dynamic>{
      'header': {
        'bill_no': '15234',
        'year': '2026',
        'date': '11/11/2026',
        'cust_name': 'عميل وهمي للتجارب-٢٥٥٦٦',
        'ref_no': '5555',
        'handing_date': 'شرخ ٢٠',
        'details': 'مرجع خزانه 14849',
        'urgent_note': 'التطريز يوم الخميس',
        'printed_at': '11/11/2026 09:23 PM',
        'printed_by': 'HOSAM',
      },
      'payment': {'total': '6000', 'paid': '0', 'remaining': '6000'},
      'models': [
        {
          'seq_no': '1',
          'beneficiary': 'احمد',
          'qty': '1',
          'pieces_count': '1',
          'measurements': {
            'L1': '56', 'L2': '16.5', 'L3': '24', 'L4': '15', 'L5': '18',
            'L6': '9', 'L7': '5.75', 'L8': '28', 'L9': '16', 'L10': '8.5',
          },
          'specs': {
            'neck_type': 'قطري',
            'hegazi_type': 'باين حشوة',
            'com_cabak_type': 'كبك قماش',
            'gabzor_type': 'قالب',
            'pocket_or_without': 'جيوب',
            'mobile_pocket': 'عادي+قلم',
            'tipper_type': 'A',
            'button_no': '45',
          },
          'pieces': [
            {
              'seq_no1': '1',
              'ohdid': '262115234',
              'cloth_name': 'قماش جاهز ع٥٨ ١',
              'cutter_name': 'احمد',
              'embroidery_no': 55,
              'hinsh': '2.69',
              'yards': '87',
              'habna_duabl': 1,
              'price': '6000',
            },
          ],
        },
      ],
      'measure_labels': {
        'L1': 'الطول', 'L2': 'الكتف', 'L3': 'طول اليد', 'L4': 'الرقبة', 'L5': 'العرض',
        'L6': 'تنزيلة اليد', 'L7': 'وسط اليد', 'L8': 'الخطوة', 'L9': 'طول الجبزور',
        'L10': 'طول الكبك',
      },
    });

    final bytes = await buildCuttingBillOfficialReceiptPdf(detail: detail);
    File('build/card.pdf').writeAsBytesSync(bytes);
    expect(bytes.length, greaterThan(2000));
  });
}
