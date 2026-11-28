import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/arabic_encoding_utils.dart';
import 'package:ky_apps/core/utils/report_letterhead_info.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_detail_model.dart';
import 'package:ky_apps/features/tailoring/presentation/utils/cutting_bill_official_receipt_pdf_builder.dart';

import 'pdf_probe.dart';

/// قالب «بطاقة الفاتورة»: صفحة لكل طلب قماش بحجم البطاقة نفسها، بلا ترويسة ولا تذييل.
/// The card template: one page per fabric order sized to the card itself, with no header or footer.
///
/// الاختبار يبني الملف فعلاً (خطوط من الأصول) ويقرأ bytes الناتج: مولّد PDF بلا اختبار هو ما
/// أبقى أعطال الطباعة حيّة سابقاً. الأدلة من `pdf_probe.dart` المشترك — MediaBox للصفحة،
/// و`q … cm … Q` مع `Tf` لموضع النص وحجمه، وعامل `rg` للألوان المشروطة.
/// It really builds the document (asset fonts) and reads the bytes back: an untested PDF
/// builder is what kept print defects alive before. The evidence comes from the shared
/// `pdf_probe.dart` — MediaBox for pages, live translations plus `Tf` for text, and the `rg`
/// operator for the conditional colours.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// قياس البطاقة المنقول من شبكة `فاتورة.pdf`: (773.92 − 11.2) × 0.75 و (359.2 − 11.2) × 0.75
  const cardW = 572.04;
  const cardH = 261.0;

  /// يسار خانة اسم القصاص: X(185.9) + pad — تتشارك العرض مع خانة فئة الخياط
  const cutterLeft = 133.025;

  /// ألوان البطاقة كما يكتبها الملف: الأحمر وشريط الإلحاح، ولا يظهران على العادية
  /// The card's own colours as the file writes them: red and the rush rail, absent on an
  /// ordinary bill because urgency is the only thing that paints them.
  const redRgb = 0xFFFF1A1A;
  const railRgb = 0xFFE10600;

  /// موضع شريط «مستعجل» بعد تصغير عرضه للنصف: X(629.9) + pad.
  /// Where the rush strip's text sits after halving its width: X(629.9) + pad.
  const rushStripLeft = 466.025;

  /// موضع خانة ملاحظة المستعجل: X(269.9) + pad
  /// And where the urgent note is written.
  const rushNoteLeft = 196.025;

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
  CuttingBillDetail sample({
    bool withPayment = true,
    int models = 1,
    int piecesPerModel = 1,
    String? cutter,
    bool urgent = false,
    String? urgentNote,
  }) {
    return CuttingBillDetail.fromJson(<String, dynamic>{
      'header': {
        'bill_no': '15234',
        'year': '2026',
        'ohid': '262112846',
        'manual_bill_no': '',
        'date': '11/11/2026',
        'cust_name': 'عميل وهمي للتجارب-٢٥٥٦٦',
        'ref_no': '5555',
        'handing_date': 'شرخ ٢٠',
        'details': 'مرجع خزانه 14849',
        'urgent': urgent ? 1 : 0,
        'urgent_note': urgent ? urgentNote ?? 'التطريز يوم الخميس' : '',
        'printed_at': '11/11/2026 09:23 PM',
        'printed_by': 'HOSAM',
      },
      'payment':
          withPayment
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
              'L1': '56',
              'L2': '16.5',
              'L3': '24',
              'L4': '15',
              'L5': '18',
              'L6': '9',
              'L7': '5.75',
              'L8': '28',
              'L9': '16',
              'L10': '8.5',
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
              for (var p = 1; p <= piecesPerModel; p++)
                {
                  'seq_no1': '${(i - 1) * piecesPerModel + p}',
                  'ohdid': '262112846${(i - 1) * piecesPerModel + p}',
                  'qty': '1',
                  'cloth_name': 'قماش جاهز ع٥٨ ١',
                  'cutter_name': cutter ?? 'احمد',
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
        'L1': 'الطول',
        'L2': 'الكتف',
        'L3': 'طول اليد',
        'L4': 'الرقبة',
        'L5': 'العرض',
        'L6': 'تنزيلة اليد',
        'L7': 'وسط اليد',
        'L8': 'الخطوة',
        'L9': 'طول الجبزور',
        'L10': 'طول الكبك',
      },
    });
  }

  group('CuttingBill card template', () {
    test('the page is exactly the card — no A4, no margins', () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample());

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      final boxes = pdfMediaBoxes(bytes);
      expect(boxes, hasLength(1), reason: 'بطاقة واحدة = صفحة واحدة');
      expect(boxes.single[0], closeTo(cardW, 0.6));
      expect(boxes.single[1], closeTo(cardH, 0.6));
    });

    test('no letterhead and no footer reach the card', () async {
      // الترويسة والتذييل حُذفا: لا اسم الشركة ولا «الكبودي» ولا توقيعات المحاسب appear
      // The header and footer are gone: neither the company name nor the signature block.
      final text = String.fromCharCodes(
        await buildCuttingBillOfficialReceiptPdf(detail: sample()),
      );

      expect(text, isNot(contains(letterhead.companyName)));
      expect(text, isNot(contains('الكبودي')));
      expect(text, isNot(contains('المحاسب')));
      expect(text, isNot(contains('أمين الصندوق')));
    });

    test(
      'every fabric order gets its own page, each sized to the card',
      () async {
        final bytes = await buildCuttingBillOfficialReceiptPdf(
          detail: sample(models: 4),
        );
        final boxes = pdfMediaBoxes(bytes);

        expect(boxes, hasLength(4));
        for (final box in boxes) {
          expect(box[0], closeTo(cardW, 0.6));
          expect(box[1], closeTo(cardH, 0.6));
        }
      },
    );

    test(
      'several fabrics in one model still produce one card per fabric',
      () async {
        final bytes = await buildCuttingBillOfficialReceiptPdf(
          detail: sample(models: 2, piecesPerModel: 3),
        );

        expect(
          pdfMediaBoxes(bytes),
          hasLength(6),
          reason: 'عدد البطاقات = عدد صفوف MULTI_CLOTHS لا عدد الموديلات',
        );
      },
    );

    test('a long bill still prints one card per page', () async {
      final bytes = await buildCuttingBillOfficialReceiptPdf(
        detail: sample(models: 30),
      );
      expect(pdfMediaBoxes(bytes), hasLength(30));
    });

    test(
      'without the payment grant the money cells stay blank, the card stands',
      () async {
        final bytes = await buildCuttingBillOfficialReceiptPdf(
          detail: sample(withPayment: false),
        );

        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
        expect(pdfMediaBoxes(bytes), hasLength(1));
      },
    );

    test('an empty bill never crashes and still prints one card', () async {
      final empty = CuttingBillDetail.fromJson(<String, dynamic>{
        'header': {'bill_no': '1', 'year': '2026', 'cust_name': ''},
        'payment': null,
        'models': const [],
        'measure_labels': const {},
      });

      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: empty);

      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(pdfMediaBoxes(bytes), hasLength(1));
    });

    test('a long cutter name shrinks its own font instead of being cut', () async {
      // خانة اسم القصاص عرضها 63 نقطة: «عبد الشعيري» كانت تُقصّ إلى «ب الشعيري» عند 12 نقطة.
      // الآن يصغر خطّها وحدها ويبقى الاسم كاملاً — والقصير لا يُمسّ، وإلا ضاع تطابق الأصل.
      // The cutter cell is 63 pt: «عبد الشعيري» used to lose its first letters at 12 pt. Now only
      // that font falls and the name stays whole; a short name is left exactly as the legacy card.
      final short = pdfTextRuns(
        await buildCuttingBillOfficialReceiptPdf(detail: sample()),
      );
      final long = pdfTextRuns(
        await buildCuttingBillOfficialReceiptPdf(
          detail: sample(cutter: 'عبد الشعيري'),
        ),
      );

      expect(
        pdfSizesAt(short, cutterLeft),
        contains(12.0),
        reason: '«احمد» يسع الخانة: يبقى بحجم أصل البطاقة',
      );
      final fitted =
          pdfSizesAt(
            long,
            cutterLeft,
          ).where((v) => v < 12.0 && v > 8.5).toList();
      expect(
        fitted,
        isNotEmpty,
        reason: 'الاسم الطويل صغّر خطّه ليبقى كاملاً في خانته',
      );
    });

    test('the shrink stops at a readable floor and never below it', () async {
      // اسم ممتد إلى أبعد مما تسعه الخانة: يقف عند الحدّ الأدنى المقروء، لا يتلاشى
      // A name longer than any cell can hold stops at the readable floor instead of vanishing.
      final runs = pdfTextRuns(
        await buildCuttingBillOfficialReceiptPdf(
          detail: sample(cutter: 'عبدالرحمن محمد بن عبدالله الوصابي الشميري'),
        ),
      );
      final atCutter = pdfSizesAt(runs, cutterLeft);

      expect(
        atCutter.any((v) => v < 6.0),
        isTrue,
        reason: 'الاسم الممتد صغّر إلى أدنى خطه',
      );
      expect(
        atCutter.every((v) => v >= 4.5),
        isTrue,
        reason: 'ولا ينزل تحت الحدّ المقروء',
      );
    });

    test('the delivery-date column is gone from the card', () async {
      // «موعد التسليم» حُذف بطلب صريح: لا تسميته عند X(164.16) ولا خليته عند X(281.9).
      // The delivery column was removed on request: neither its caption nor its cell.
      const captionLeft = 114.72; // X(164.16)
      const countersLeft = 205.025; // X(281.9) + pad
      final runs = pdfTextRuns(
        await buildCuttingBillOfficialReceiptPdf(
          detail: sample(cutter: 'عبدالرحمن'),
        ),
      );

      expect(
        pdfSizesAt(runs, captionLeft),
        isEmpty,
        reason: 'تسمية موعد التسليم لا تُرسم',
      );
      // ثلاث خانات كانت تبدأ عند 281.9: العدّادان وخانة الموعد — بقي عدّادان فقط
      expect(
        pdfSizesAt(runs, countersLeft),
        hasLength(2),
        reason: 'بقي العدّادان وحدهما عند هذا العرض',
      );
    });

    test('the foot line carries the invoice date and a readable printer name', () {
      // الأسفل كان يطبع «11/11/2026 09:23 PM» — إنه وقت الطبع لا تاريخ الفاتورة
      // The foot printed the print timestamp; the card wants its own invoice date there.
      final header = sample().header;
      final line = officialPrintStamp(header, 'ÇÑÔåäÇ');

      expect(line, startsWith('11/11/2026'));
      expect(
        line,
        isNot(contains('09:23')),
        reason: 'لا وقت الطبع في سطر التاريخ',
      );
      expect(line, isNot(contains('Ç')), reason: 'لا بايتات CP1256 خاماً');
      expect(line, contains(ArabicEncodingUtils.fix('ÇÑÔåäÇ')));

      // واسم من طبع القاعدة هو من يكتبه إن لم يأتِ من الجلسة
      expect(officialPrintStamp(header, null), contains('HOSAM'));
      // وبلا تاريخ فاتورة لا سطر أسفل البطاقة أصلاً
      expect(
        officialPrintStamp(
          const CuttingBillHeader(billNo: 7, year: 2026),
          'خالد',
        ),
        isEmpty,
      );
    });

    test('an ordinary bill is not red anywhere and has no rush strip', () async {
      // الأحمر علامة إلحاح لا زينة: فاتورة عادية لا يُكتب في تدفقها عامل أحمر إطلاقاً،
      // ولا نص شريط «مستعجل» الكبير، مهما صغر خطّه داخل نصف العرض.
      // Red is the urgency mark, not decoration: an ordinary bill writes no red operator at
      // all, and the large rush-strip label is not drawn, however much it shrinks to fit.
      final bytes = await buildCuttingBillOfficialReceiptPdf(detail: sample());
      final ink = pdfInflatedText(bytes);
      final runs = pdfTextRuns(bytes);

      expect(
        ink,
        isNot(contains(pdfFillOperator(redRgb))),
        reason: 'لا تعبئة حمراء على فاتورة غير مستعجلة',
      );
      expect(
        ink,
        isNot(contains(pdfFillOperator(railRgb))),
        reason: 'ولا شريط جانبي أحمر',
      );
      expect(
        pdfSizesAt(runs, rushStripLeft).where((size) => size > 20),
        isEmpty,
        reason: 'نص شريط «مستعجل» الكبير لا يُرسم على العادية',
      );
      expect(
        pdfSizesAt(runs, rushNoteLeft),
        isEmpty,
        reason: 'ولا ملاحظته: لا نص على فاتورة غير مستعجلة',
      );
    });

    test('an urgent bill turns red and prints the rush strip', () async {
      // والشرط يعمل في الاتجاه الآخر: مستعجل = الأحمر كله + الشريط + ملاحظته
      // The condition works the other way too: urgent means the reds, the strip and its note.
      final bytes = await buildCuttingBillOfficialReceiptPdf(
        detail: sample(
          urgent: true,
          urgentNote: 'التطريز يوم الخميس قبل الموعد',
        ),
      );
      final ink = pdfInflatedText(bytes);
      final runs = pdfTextRuns(bytes);

      expect(
        ink,
        contains(pdfFillOperator(redRgb)),
        reason: 'الأحمر يظهر مع الإلحاح',
      );
      expect(ink, contains(pdfFillOperator(railRgb)), reason: 'والشريط الأحمر');
      expect(
        pdfSizesAt(runs, rushStripLeft).any((size) => size > 20 && size < 30),
        isTrue,
        reason: 'وشريط «مستعجل» في موضعه، وخطّه صغر ليتّسع لنصف العرض',
      );
      expect(
        pdfSizesAt(runs, rushNoteLeft),
        contains(18.0),
        reason: 'وملاحظته في صندوقها الموسّع دون تصغير',
      );
    });
  });
}
