import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';

/// نماذج إنشاء فاتورة التفصيل — التحليل والتعبئة الافتراضية والمجاميع والاقتراحات
/// The creation models — parsing, the default fill mirror, totals and suggestions.
///
/// ── التعبئة الافتراضية هنا مرآة حرفية لخوارزمية DEFAULT_MEASURMENT (الخطة §9.3):
///    L1≥50 وL5<17 ⇒ MIN لكل حقل من صفوف نفس ROUND(L1) · L1<50 ⇒ صف واحد فقط (التعدد
///    لا يملأ) · غير ذلك ⇒ صف واحد بنفس (L1, L5) — والحقول المكتوبة يدوياً لا تُمس.
/// ── The fill here mirrors the legacy algorithm literally, including the multiplicity
///    rule and the untouched hand-typed fields.
void main() {
  group('TailoringCreateReference parsing', () {
    test('parses the default cash account of the reference', () {
      final ref = TailoringCreateReference.fromJson({
        'default_cash_account': '12110001',
        'accounts': {
          'cash': [
            {'acc_no': '12110001', 'name': 'الصندوق الرئيسي ريال يمني'},
          ],
        },
      });

      expect(ref.defaultCashAccount, 12110001);
      expect(
        TailoringCreateReference.fromJson({}).defaultCashAccount,
        isNull,
      );
    });

    test('parses the full payload with string numbers as Oracle sends them', () {
      final ref = TailoringCreateReference.fromJson({
        'next': {
          'bill_no': '22202',
          'manual_bill_no': '15463',
          'year': '2026',
          'ohid_preview': '262115463',
        },
        'bill_kinds': [
          {'value': '1', 'label': 'عادية'},
        ],
        'bill_type': {'value': '2', 'label': 'آجل'},
        'payment_methods': ['1-سند قبض نقدي'],
        'measure_labels': {'L1': 'الطول', 'L10': 'طول الكبك'},
        'model_families': [
          {'value': '1', 'label': 'قطري', 'type_no': '301'},
          {'value': '4', 'label': 'قطريA', 'type_no': '304'},
        ],
        'specs': {
          'button_type': [
            {'value': 'طقطق', 'group': '11'},
          ],
        },
        'default_requests': [
          {
            'typeno': '301',
            'button_type': 'طقطق',
            'neck_type': 'قلاب',
          },
        ],
        'default_measurements': [
          {
            'l1': '62', 'l2': '19', 'l3': '26.5', 'l4': '17', 'l5': '25',
            'l6': '11', 'l7': '7.5', 'l8': '33', 'l9': '17.5', 'l10': '9.5',
          },
        ],
        'width_types': [
          {'value': 'عرضين', 'label': 'قماش عرضين 58', 'width_type': '1'},
        ],
        'colors': [
          {'value': '1', 'label': 'أزرق'},
        ],
        'accounts': {
          'credit': [
            {'acc_no': '41210001', 'name': 'مبيعات آجلة'},
          ],
          'cash': [
            {'acc_no': '12110005', 'name': 'صندوق محمد السريحي'},
          ],
        },
        'limits': {'max_models': '20', 'max_pieces': '200', 'max_text': '180'},
      });

      expect(ref.next?.billNo, 22202);
      expect(ref.next?.ohidPreview, 262115463);
      expect(ref.families, hasLength(2));
      expect(ref.families[1].label2, 'قطريA');
      expect(ref.specs['button_type']?.first.group, 11);
      expect(ref.defaultMeasurements.single.l1, 62);
      expect(ref.defaultMeasurements.single.values['l3'], 26.5);
      expect(ref.creditAccounts.single.accNo, 41210001);
      expect(ref.cashAccounts.single.accNo, 12110005);
      expect(ref.maxModels, 20);
      expect(ref.labelFor('L10'), 'طول الكبك');
      expect(ref.labelFor('L11'), 'L11');
    });

    test('the suggestions for a family come from its type number', () {
      final ref = TailoringCreateReference.fromJson({
        'default_requests': [
          {'typeno': '304', 'button_type': 'طقطق', 'com_cabak_type': 'ساده'},
        ],
      });

      // العائلة 4 (قطريA) نوعها 304 / family 4 is type 304
      final suggestion = ref.suggestionFor(4);
      expect(suggestion?.comCabakType, 'ساده');
      expect(ref.suggestionFor(7), isNull);
    });
  });

  group('TailoringMeasurementsDraft default fill', () {
    final rows = [
      // L1=62 group: five rows, MIN values matter for the (L1>=50, L5<17) branch
      TailoringDefaultMeasure.fromJson({
        'l1': '62', 'l2': '19', 'l3': '26.5', 'l4': '17', 'l5': '25',
        'l6': '11', 'l7': '7.5', 'l8': '33', 'l9': '17.5', 'l10': '9.5',
      }),
      TailoringDefaultMeasure.fromJson({
        'l1': '62', 'l2': '18', 'l3': '25', 'l4': '16', 'l5': '24',
        'l6': '10', 'l7': '7', 'l8': '32', 'l9': '17', 'l10': '9',
      }),
      // L1=55, L5=12 → the (L1>=50, L5<17) branch's MIN input
      TailoringDefaultMeasure.fromJson({
        'l1': '55', 'l2': '20', 'l3': '27', 'l4': '18', 'l5': '20',
        'l6': '12', 'l7': '8', 'l8': '34', 'l9': '18', 'l10': '10',
      }),
      TailoringDefaultMeasure.fromJson({
        'l1': '55', 'l2': '19.5', 'l3': '26', 'l4': '17.5', 'l5': '21',
        'l6': '11.5', 'l7': '7.5', 'l8': '33', 'l9': '17.5', 'l10': '9.5',
      }),
      // L1=48 (L1<50) with a twin → multiplicity must fill nothing
      TailoringDefaultMeasure.fromJson({
        'l1': '48', 'l2': '18', 'l3': '25', 'l4': '16', 'l5': '22',
        'l6': '10', 'l7': '7', 'l8': '32', 'l9': '17', 'l10': '9',
      }),
      TailoringDefaultMeasure.fromJson({
        'l1': '48', 'l2': '17', 'l3': '24', 'l4': '15', 'l5': '23',
        'l6': '9', 'l7': '6', 'l8': '31', 'l9': '16', 'l10': '8',
      }),
      // L1=45, L5=15 unique below 50 → the single-row branch
      TailoringDefaultMeasure.fromJson({
        'l1': '45', 'l2': '16', 'l3': '23', 'l4': '14', 'l5': '15',
        'l6': '8', 'l7': '5.5', 'l8': '30', 'l9': '15', 'l10': '7.5',
      }),
    ];

    TailoringMeasurementsDraft draftWith(String l1, String l5) {
      final d = TailoringMeasurementsDraft();
      d.controllers['l1']!.text = l1;
      d.controllers['l5']!.text = l5;
      return d;
    }

    test('L1>=50 with L5<17 fills the MIN of each field over the same ROUND(L1)', () {
      final d = draftWith('55', '12');
      d.applyDefaults(rows);

      // MIN على صفوف 55: l2=19.5, l3=26, l4=17.5, l6=11.5, l7=7.5, l8=33, l9=17.5, l10=9.5
      expect(d.textOf('l2'), '19.5');
      expect(d.textOf('l3'), '26');
      expect(d.textOf('l4'), '17.5');
      expect(d.textOf('l6'), '11.5');
      expect(d.textOf('l10'), '9.5');
    });

    test('L1<50 fills only when exactly one row matches ROUND(L1)', () {
      final unique = draftWith('45', '15');
      unique.applyDefaults(rows);
      expect(unique.textOf('l2'), '16');
      expect(unique.textOf('l8'), '30');

      // التعدد: صفّا 48 معًا ⇒ لا ملء إطلاقًا (دلالة الأصل)
      // The twin 48 rows ⇒ nothing filled, exactly like the legacy SELECT INTO.
      final twin = draftWith('48', '22');
      twin.applyDefaults(rows);
      expect(twin.textOf('l2'), '');
      expect(twin.textOf('l10'), '');
    });

    test('L1>=50 with L5>=17 fills from the exact (L1, L5) row', () {
      final d = draftWith('62', '24');
      d.applyDefaults(rows);

      // الصف المطابق: (62, 24) — القيم تُقرأ منه حرفياً / the (62, 24) row verbatim.
      expect(d.textOf('l2'), '18');
      expect(d.textOf('l5'), '24'); // المدخل نفسه لا يُمس / the input is untouched.
      expect(d.textOf('l10'), '9');
    });

    test('a hand-typed field is never overwritten by a later fill', () {
      final d = draftWith('55', '12');
      d.controllers['l3']!.text = '31'; // المستخدم كتب يدوياً / typed by the user
      d.applyDefaults(rows);

      // المعبأ آلياً يأخذ MIN، والمكتوب يدوياً يبقى / auto-filled MIN, hand-typed stays.
      expect(d.textOf('l3'), '31');
      expect(d.textOf('l2'), '19.5');
    });

    test('a missing (L1, L5) row fills nothing', () {
      final d = draftWith('70', '30');
      d.applyDefaults(rows);
      expect(d.textOf('l2'), '');
      expect(d.textOf('l10'), '');
    });
  });

  group('measurement bounds', () {
    test('the accepted range of every measure matches the user definition', () {
      // الحدود المحدّثة بقرار المستخدم (أدنى الطول 15 وأعلى العرض 40…)
      // The updated bounds per the user's decision (length min 15, width max 40…).
      const expected = {
        'l1': (15.0, 70.0),
        'l5': (10.0, 40.0),
        'l2': (8.0, 23.0),
        'l3': (7.0, 30.0),
        'l4': (8.0, 23.0),
        'l6': (4.0, 15.0),
        'l7': (3.0, 10.0),
        'l8': (10.0, 40.0),
        'l9': (8.0, 20.0),
        'l10': (5.0, 13.0),
      };

      expect(tailoringMeasureBounds, expected);
    });

    test('a value inside the range passes and an outside value is refused', () {
      expect(tailoringMeasureError('l1', 15), isNull);
      expect(tailoringMeasureError('l1', 70), isNull);
      expect(tailoringMeasureError('l1', 14.5), isNotNull);
      expect(tailoringMeasureError('l1', 71), isNotNull);

      expect(tailoringMeasureError('l5', 40), isNull);
      expect(tailoringMeasureError('l5', 40.1), isNotNull);
      expect(tailoringMeasureError('l5', 9.9), isNotNull);

      // الحدود العليا الحرفية للبقية / the literal upper bounds of the rest.
      expect(tailoringMeasureError('l2', 23), isNull);
      expect(tailoringMeasureError('l2', 24), isNotNull);
      expect(tailoringMeasureError('l3', 30), isNull);
      expect(tailoringMeasureError('l3', 31), isNotNull);
      expect(tailoringMeasureError('l4', 23), isNull);
      expect(tailoringMeasureError('l4', 24), isNotNull);
      expect(tailoringMeasureError('l6', 15), isNull);
      expect(tailoringMeasureError('l6', 16), isNotNull);
      expect(tailoringMeasureError('l7', 10), isNull);
      expect(tailoringMeasureError('l7', 11), isNotNull);
      expect(tailoringMeasureError('l8', 40), isNull);
      expect(tailoringMeasureError('l8', 41), isNotNull);
      expect(tailoringMeasureError('l9', 20), isNull);
      expect(tailoringMeasureError('l9', 21), isNotNull);
      expect(tailoringMeasureError('l10', 13), isNull);
      expect(tailoringMeasureError('l10', 14), isNotNull);
    });

    test('a blank value is left to the required check', () {
      expect(tailoringMeasureError('l1', null), isNull);
    });

    test('the mandatory spec list covers the six model fields without button no', () {
      final specs = TailoringSpecsDraft();

      expect(specs.missingRequired(), hasLength(6));
      expect(specs.missingRequired(), contains('نوع الأزرار'));
      expect(specs.missingRequired(), contains('جيب الصدر'));
      // «رقم الزر» اختياري — لا يظهر ضمن الإلزامي (طلب المستخدم الحرفي)
      // Button No is optional — it is not among the mandatory fields.
      expect(specs.missingRequired(), isNot(contains('رقم الزر')));

      specs
        ..buttonType = 'طقطق'
        ..comCabakType = 'ساده'
        ..neckType = 'قلاب'
        ..pocketOrWithout = 'جيوب'
        ..gabzorType = 'باين'
        ..mobilePocket = 'عادي';

      expect(specs.missingRequired(), isEmpty);
    });
  });

  group('TailoringSpecsDraft suggestions', () {
    test('suggestions fill the blanks only and never touch manual picks', () {
      final specs = TailoringSpecsDraft(buttonType: 'زرار رسمي');
      specs.applySuggestion(TailoringDefaultRequest.fromJson({
        'typeno': '301',
        'button_type': 'طقطق',
        'com_cabak_type': 'كبك قماش',
        'neck_type': 'قلاب',
        'pocket_or_without': 'جيوب',
        'gabzor_type': 'باين حشوة',
        'mobile_pocket': 'عادي',
      }));

      expect(specs.buttonType, 'زرار رسمي'); // المختار يدوياً باقٍ / the manual pick stays.
      expect(specs.comCabakType, 'كبك قماش');
      expect(specs.neckType, 'قلاب');
      expect(specs.mobilePocket, 'عادي');
    });

    test('toJson sends the button type and skips blank strings', () {
      final specs = TailoringSpecsDraft(buttonType: 'طقطق');
      specs.comCabakType = '  ';
      final json = specs.toJson();

      expect(json['button_type'], 'طقطق');
      expect(json.containsKey('com_cabak_type'), isFalse);
    });
  });

  group('TailoringPieceDraft', () {
    test('the availability warning is soft and skips customer cloth', () {
      final shop = TailoringPieceDraft(
        sanfNo: 1986,
        sanfDno: 10101051801,
        clothName: 'العمران',
        clothType: 'عرضين',
        hinsh: 70,
        yards: 1.94,
        available: 1.5,
        price: 11000,
      );

      expect(shop.availabilityWarningText, isNotNull);

      final customerCloth = shop.copyWith();
      final own = TailoringPieceDraft(
        sanfNo: 1986,
        sanfDno: 10101051801,
        clothName: 'العمران',
        clothType: 'عرضين',
        hinsh: 70,
        yards: 1.94,
        available: 1.5,
        price: 11000,
        fromStore: 2,
      );

      // قماش الزبون لا يُخصم أصلاً فلا تحذير / customer cloth is never deducted.
      expect(own.availabilityWarningText, isNull);
      expect(customerCloth.displayLabel, contains('70 هنش'));
    });

    test('toJson carries the write contract fields only', () {
      final piece = TailoringPieceDraft(
        sanfNo: 1986,
        sanfDno: 10101051801,
        clothName: 'العمران',
        clothType: 'عرضين',
        price: 11000,
        habnaDuabl: true,
        tatryzIn: true,
        tatryzNo: 9,
      );

      final json = piece.toJson();
      expect(json['sanf_no'], 1986);
      expect(json['sanf_dno'], 10101051801);
      expect(json['cloth_type'], 'عرضين');
      expect(json['price'], 11000);
      expect(json['from_store'], 1);
      expect(json['habna_duabl'], isTrue);
      expect(json['tatryz_no'], 9);
      expect(json.containsKey('hinsh'), isFalse); // الخادم يعيد الحساب / server recomputes.
      expect(json.containsKey('cloth_name'), isFalse);
    });

    test('copyWith keeps the local identity across edits', () {
      final piece = TailoringPieceDraft(
        sanfNo: 1,
        sanfDno: 2,
        clothName: 'a',
        clothType: 'عرضين',
        price: 5,
      );

      expect(piece.copyWith(price: 7).localId, piece.localId);
    });

    test('the previewed sub-order number survives an edit', () {
      final piece = TailoringPieceDraft(
        sanfNo: 1,
        sanfDno: 2,
        clothName: 'a',
        clothType: 'عرضين',
        price: 5,
        ohdidPreview: 2621154631,
      );

      expect(piece.copyWith(price: 7).ohdidPreview, 2621154631);
    });

    test('withFabric changes the fabric without changing the stored piece identity', () {
      final original = TailoringPieceDraft(
        localId: 7,
        serverSeqNo1: 71,
        sanfNo: 5,
        sanfDno: 9,
        clothName: 'قماش أسود',
        clothType: 'عرضين',
        price: 1000,
        fromStore: 2,
        gabzorHand: true,
        tatryzIn: true,
        tatryzNo: 12,
        buttonNo: '4',
        habnaDuabl: true,
        hinsh: 70,
        yards: 1.94,
        ohdidPreview: 2621154631,
      );
      final picked = TailoringPieceDraft(
        sanfNo: 1986,
        sanfDno: 10101051801,
        clothName: 'العمران',
        clothType: 'عرضين/58',
        price: 11000,
        fromStore: 1,
        hinsh: 72,
        yards: 2.01,
        sanfCost: 8500,
        stkCost: 9000,
      );

      final changed = original.withFabric(picked);

      expect(changed.localId, original.localId);
      expect(changed.serverSeqNo1, original.serverSeqNo1);
      expect(changed.ohdidPreview, original.ohdidPreview);
      expect(changed.sanfNo, picked.sanfNo);
      expect(changed.sanfDno, picked.sanfDno);
      expect(changed.clothName, picked.clothName);
      expect(changed.clothType, picked.clothType);
      expect(changed.price, picked.price);
      expect(changed.fromStore, picked.fromStore);
      expect(changed.hinsh, picked.hinsh);
      expect(changed.yards, picked.yards);
      expect(changed.sanfCost, picked.sanfCost);
      expect(changed.stkCost, picked.stkCost);
      expect(changed.gabzorHand, isTrue);
      expect(changed.tatryzIn, isTrue);
      expect(changed.tatryzNo, 12);
      expect(changed.buttonNo, '4');
      expect(changed.habnaDuabl, isTrue);
      expect(changed.toJson()['seq_no1'], 71);
    });

    test('withQuote refreshes consumption and pricing for the model fabrics', () {
      final piece = TailoringPieceDraft(
        sanfNo: 1,
        sanfDno: 2,
        clothName: 'a',
        clothType: 'عرضين',
        price: 11000,
        defaultPrice: 11000,
        hinsh: 70,
        yards: 1.94,
        sanfCost: 8500,
      );

      final updated = piece.withQuote(
        const TailoringClothQuote(
          hinsh: 78,
          yards: 2.16,
          sanfCost: 9200,
          stkCost: 1200,
          defaultPrice: 12500,
        ),
      );

      expect(updated.localId, piece.localId);
      expect(updated.hinsh, 78);
      expect(updated.yards, 2.16);
      expect(updated.sanfCost, 9200);

      // السعر الذي لم يُعدّل يدوياً يتبع التسعير الجديد / an untouched price follows.
      expect(updated.price, 12500);

      // السعر اليدوي يبقى كما كتبه المستخدم / a hand-set price stays.
      final manual = piece.copyWith(price: 9900);
      final after = manual.withQuote(
        const TailoringClothQuote(defaultPrice: 12500, hinsh: 78),
      );

      expect(after.price, 9900);
      expect(after.hinsh, 78);
    });
  });

  group('TailoringModelDraft', () {
    test('copyForEdit is an independent working copy with its own controllers', () {
      final model = TailoringModelDraft(family: 4)
        ..tailorGrade = '2-B'
        ..beneficiary = 'أحمد'
        ..notes = 'ملاحظة';
      model.measurements.controllers['l1']!.text = '38';
      model.measurements.controllers['l5']!.text = '14';
      model.specs
        ..buttonType = 'طقطق'
        ..comCabakType = 'ساده';
      model.pieces.add(
        TailoringPieceDraft(
          sanfNo: 1,
          sanfDno: 2,
          clothName: 'قماش',
          clothType: 'عرضين',
          price: 11000,
        ),
      );

      final copy = model.copyForEdit();

      expect(copy.family, 4);
      expect(copy.tailorGrade, '2-B');
      expect(copy.beneficiary, 'أحمد');
      expect(copy.measurements.controllers['l1']!.text, '38');
      expect(copy.specs.buttonType, 'طقطق');
      expect(copy.pieces, hasLength(1));

      // الكتابة في النسخة لا تمس الأصل (الخروج بلا حفظ يترك الموديل كما هو)
      // Writing the copy never touches the original (closing without save discards it).
      copy.measurements.controllers['l1']!.text = '60';
      copy.specs.buttonType = 'رسمي';
      copy.pieces.add(model.pieces.first);

      expect(model.measurements.textOf('l1'), '38');
      expect(model.specs.buttonType, 'طقطق');
      expect(model.pieces, hasLength(1));
    });

    test('measurementsError rejects the missing and the out-of-bounds values', () {
      final model = TailoringModelDraft(family: 1);
      String label(String key) => key.toUpperCase();

      expect(model.measurementsError(label), 'L1 مطلوب');

      model.measurements.controllers['l1']!.text = '38';
      model.measurements.controllers['l5']!.text = '14';
      expect(model.measurementsError(label), isNull);

      model.measurements.controllers['l1']!.text = '80';
      expect(model.measurementsError(label), contains('L1'));
      expect(model.measurementsError(label), contains('70'));
    });

    test('loading a previous model fills measurements and specs without fabrics', () {
      final model = TailoringModelDraft(family: 1);
      final reference = TailoringCreateReference.fromJson({
        'default_requests': [
          {'typeno': '302', 'button_type': 'طقطق'},
        ],
      });

      model.loadFromPrevious(
        TailoringPreviousModelDetail.fromJson({
          'bill_no': '22096',
          'year': '2026',
          'seq_no': '85965',
          'shape_style_no': '2',
          'beneficiary': 'أحمد',
          'measurements': {'l1': 38, 'l5': 14, 'l3': 16},
          'specs': {'button_type': 'طقطق', 'neck_type': 'قلاب'},
        }),
        reference,
      );

      expect(model.family, 2);
      expect(model.beneficiary, 'أحمد');
      expect(model.measurements.textOf('l1'), '38');
      expect(model.measurements.textOf('l3'), '16');
      expect(model.specs.neckType, 'قلاب');
      // الاقتراح يملأ الناقص من DEFAULT_REQUESTS / the suggestion fills the gap.
      expect(model.specs.buttonType, 'طقطق');
      expect(model.pieces, isEmpty); // الأقمشة تُختار من جديد / fabrics are picked fresh.
    });

    test('toMeasurementsJson sends the numbers the server validates', () {
      final model = TailoringModelDraft(family: 1);
      model.measurements.controllers['l1']!.text = '38';
      model.measurements.controllers['l5']!.text = '14.5';

      final json = model.toMeasurementsJson();
      expect(json['l1'], 38.0);
      expect(json['l5'], 14.5);
      expect(json.containsKey('l2'), isFalse);
    });

    test('the model total is the sum of its piece prices', () {
      final model = TailoringModelDraft(family: 1);
      model.pieces.add(TailoringPieceDraft(
        sanfNo: 1, sanfDno: 11, clothName: 'a', clothType: 'عرضين', price: 11000,
      ));
      model.pieces.add(TailoringPieceDraft(
        sanfNo: 2, sanfDno: 22, clothName: 'b', clothType: 'عرض', price: 9500,
      ));

      expect(model.total, 20500);
    });
  });

  group('TailoringClothQuote', () {
    test('the calculated status exposes the default price and no warning', () {
      final quote = TailoringClothQuote.fromJson({
        'hinsh': '70',
        'yards': '1.94',
        'available': '66.9',
        'enough': '1',
        'default_price': '11000',
        'pricing_status': 'calculated',
        'stk_cost': '1000',
        'estimated_cost': '3800',
        'sanf_cost': '8500',
      });

      expect(quote.calculated, isTrue);
      expect(quote.defaultPrice, 11000);
      expect(quote.availabilityWarning, isNull);
      expect(quote.statusMessage, 'سعر محسوب آلياً');
    });

    test('manual_required and insufficient stock surface their messages', () {
      final manual = TailoringClothQuote.fromJson({
        'yards': '2.5',
        'available': '1',
        'enough': '0',
        'pricing_status': 'manual_required',
        'pricing_message': 'أدخل السعر يدوياً',
      });

      expect(manual.calculated, isFalse);
      expect(manual.statusMessage, 'أدخل السعر يدوياً');
      expect(manual.availabilityWarning, contains('المتوفر 1 ياردة فقط'));
    });
  });

  group('TailoringCreateResult', () {
    test('parses the save response numbers as strings', () {
      final result = TailoringCreateResult.fromJson({
        'bill_no': '22202',
        'year': '2026',
        'manual_bill_no': '15463',
        'ohid': '262115463',
        'entry_no': '5260007860',
        'total': '11000',
        'paid': '5000',
        'remaining': '6000',
        'pieces_count': '1',
        'customer_created': '1',
      });

      expect(result.billNo, 22202);
      expect(result.ohid, 262115463);
      expect(result.total, 11000);
      expect(result.remaining, 6000);
      expect(result.customerCreated, isTrue);
    });
  });

  group('the tailor grade and the base styles', () {
    final reference = TailoringCreateReference.fromJson({
      'model_families': [
        {'value': '1', 'label': 'قطري', 'type_no': '301'},
        {'value': '2', 'label': 'حجازي', 'type_no': '302'},
        {'value': '4', 'label': 'قطريA', 'type_no': '304'},
        {'value': '5', 'label': 'قطريB', 'type_no': '305'},
        {'value': '6', 'label': 'قطريC', 'type_no': '306'},
        {'value': '9', 'label': 'قطري جاهز', 'type_no': '309'},
      ],
    });

    test('the graded families decompose by the user grade list', () {
      // قائمة المستخدم: A وB فقط تطابق عائلات موجودة؛ C خارج قائمة الفئات الأربع
      // The user's list: A and B match existing families; C is outside the four grades.
      expect(tailoringFamilyGrade(1, reference), '');
      expect(tailoringFamilyGrade(4, reference), 'A');
      expect(tailoringFamilyGrade(5, reference), 'B');
      expect(tailoringFamilyGrade(6, reference), '');
      expect(tailoringFamilyGrade(9, reference), '');
    });

    test('composing base + grade reproduces the measured families', () {
      // الفئات الأربع الوحيدة كما حددها المستخدم: 1-A / 2-B / 3-AA / 4-BB
      // The only four grades as the user defined: 1-A / 2-B / 3-AA / 4-BB.
      final a = tailoringGrades[0];
      final b = tailoringGrades[1];
      final aa = tailoringGrades[2];
      final bb = tailoringGrades[3];

      expect(a.display, '1-A');
      expect(b.display, '2-B');
      expect(aa.display, '3-AA');
      expect(bb.display, '4-BB');

      expect(tailoringComposeFamily(1, a, reference), 4);
      expect(tailoringComposeFamily(1, b, reference), 5);
      // AA وBB ليس لهما عائلات في القاموس — تعود لنمط الأساس
      // AA and BB have no families in the dictionary — the base style stays.
      expect(tailoringComposeFamily(1, aa, reference), 1);
      expect(tailoringComposeFamily(1, bb, reference), 1);
      expect(tailoringComposeFamily(2, a, reference), 2);
    });

    test('the grade list carries the four options only', () {
      expect(tailoringGrades, hasLength(4));
    });
  });

  group('TailoringFabricVariant width', () {
    test('the width comes from history and falls back to the legacy default', () {
      final fromHistory = TailoringFabricVariant.fromJson({
        'SANF_DNO': '10101051801',
        'SANF_DNAME': 'العمران مقلم ملون ع58',
        'AVAILABLE': '66.9',
        'cloth_type': 'عرضين',
      });

      expect(fromHistory.displayWidth, 'عرضين');

      final noHistory = TailoringFabricVariant.fromJson({
        'SANF_DNO': '10101051802',
        'SANF_DNAME': 'العمران أبيض',
        'AVAILABLE': '10',
      });

      expect(noHistory.clothType, isNull);
      expect(noHistory.displayWidth, 'عرضين');
    });
  });
}
