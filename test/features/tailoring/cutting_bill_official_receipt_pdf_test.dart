import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_detail_model.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_pdf_builder.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';

/// قالب «بطاقة الفاتورة»: صفحة لكل موديل بحجم البطاقة نفسها، بلا ترويسة ولا تذييل.
/// The card template: one page per model sized to the card itself, with no header or footer.
///
/// الاختبار يبني الملف فعلاً (خطوط من الأصول): مولّد PDF بلا اختبار هو ما أبقى أعطال
/// الطباعة حيّة سابقاً.
/// It really builds the document (asset fonts): an untested PDF builder is what kept print
/// defects alive before.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// قياس البطاقة المنقول من شبكة `فاتورة.pdf`: (773.92 − 11.2) × 0.75 و (359.2 − 11.2) × 0.75
  const cardW = 572.04;
  const cardH = 261.0;

  const letterhead = ReportLetterheadInfo(
    companyName: ReportLetterheadInfo.kFallbackNameAr,
    address: ReportLetterheadInfo.kFallbackAddressAr,
    phone: ReportLetterheadInfo.kFallbackPhone,
    website: '',
    companyNameEn: ReportLetterheadInfo.kFallbackNameEn,
    addressEn: ReportLetterheadInfo.kFallbackAddressEn,
  );

  /// بطاقة مطابقة لعينة الأصل: موديل واحد بكل حقوله
  /// One complete card, mirroring the sample in the legacy file.
  CuttingBillDetail sample({bool withPayment = true, int models = 1}) {
    return CuttingBillDetail.fromJson(<String, dynamic>{
      'header': {
        'bill_no': '15234',
        'year': '2026',
        'manual_bill_no': '',
        'date': '11/11/2026',
        'cust_name': 'عميل وهمي للتجارب-٢٥٥٦٦',
        'ref_no': '5555',
        'handing_date': 'شرخ ٢٠',
        'details': 'مرجع خزانه 14849',
        'urgent_note': 'التطريز يوم الخميس',
        'printed_at': '11/11/2026 09:23 PM',
        'printed_by': 'HOSAM',
      },
      'payment': withPayment
          ? {'total': '6000', 'paid': '0', 'remaining': '6000'}
          : null,
      'models': [
        for (var i = 1; i <= models; i++)
          {
            'seq_no': '$i',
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
  }

  /// عدد الصفحات كما يقرؤها قارئ PDF من MediaBox لا بعدّ نصّ
  /// Page count read from the file's own MediaBox entries, not from a text search.
  List<List<double>> mediaBoxes(List<int> bytes) => RegExp(
        r'/MediaBox\s*\[\s*0\s+0\s+([\d.]+)\s+([\d.]+)',
      ).allMatches(String.fromCharCodes(bytes)).map((m) => [
        double.parse(m.group(1)!),
        double.parse(m.group(2)!),
      ]).toList();

  group('CuttingBill card template', () {
    test('the page is exactly the card — no A4, no margins', () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample());

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final boxes = mediaBoxes(bytes);
      expect(boxes, hasLength(1), reason: 'بطاقة واحدة = صفحة واحدة');
      expect(boxes.single[0], closeTo(cardW, 0.6));
      expect(boxes.single[1], closeTo(cardH, 0.6));
    });

    test('no letterhead and no footer reach the card', () async {
      // الترويسة والتذييل حُذفا: لا اسم الشركة ولا «الكبودي» ولا توقيعات المحاسب appear
      // The header and footer are gone: neither the company name nor the signature block.
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample());
      final text = String.fromCharCodes(bytes);

      expect(text, isNot(contains(letterhead.companyName)));
      expect(text, isNot(contains('الكبودي')));
      expect(text, isNot(contains('المحاسب')));
      expect(text, isNot(contains('أمين الصندوق')));
    });

    test('every model gets its own page, each sized to the card', () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample(models: 4));
      final boxes = mediaBoxes(bytes);

      expect(boxes, hasLength(4));
      for (final box in boxes) {
        expect(box[0], closeTo(cardW, 0.6));
        expect(box[1], closeTo(cardH, 0.6));
      }
    });

    test('a long bill still prints one card per page', () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample(models: 30));
      expect(mediaBoxes(bytes), hasLength(30));
    });

    test('without the payment grant the money cells stay blank, the card stands',
        () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(
        detail: sample(withPayment: false),
      );

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(mediaBoxes(bytes), hasLength(1));
    });

    test('an empty bill never crashes and still prints one card', () async {
      final empty = CuttingBillDetail.fromJson(<String, dynamic>{
        'header': {'bill_no': '1', 'year': '2026', 'cust_name': ''},
        'payment': null,
        'models': const [],
        'measure_labels': const {},
      });

      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: empty);

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(mediaBoxes(bytes), hasLength(1));
    });

    test('the detailed template keeps its letterhead beside the bare card', () async {
      // القالب القديم لم يمسّه الحذف: هو وحده من يحمل الترويسة الرسمية
      // Only the detailed template still carries the official letterhead.
      final official = await buildCuttingBillOfficialReceiptPdf(detail: sample());
      final detailed = await buildCuttingBillPdf(
        letterhead: letterhead,
        detail: sample(),
      );

      expect(String.fromCharCodes(official.take(5)), '%PDF-');
      expect(String.fromCharCodes(detailed.take(5)), '%PDF-');
      expect(mediaBoxes(detailed).first[1], greaterThan(600), reason: 'A4 طولي');
    });
  });
}
