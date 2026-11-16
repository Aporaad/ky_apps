import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/sales/data/models/sales_form_models.dart';

/// اختبارات نماذج المرحلة ب — المراجع، سطور المسودة، المجاميع، وحمولة الكتابة.
/// Phase B model tests — references, draft lines, totals, and the write payload.
void main() {
  group('SalesReference', () {
    test('reads the reference payload and resolves each bill type', () {
      final reference = SalesReference.fromJson(const {
        'bill_types': [
          {'value': '1', 'label': 'نقدي'},
          {'value': 2, 'label': 'آجل'},
        ],
        'revenue_accounts': {'1': '41110001', '2': 41210001},
        'return_accounts': {'1': 37110001, '2': '37210001'},
        'max_lines': '150',
        'stores': [
          {'store_no': 1, 'store_name': 'المخزن الرئيسي', 'inv_acc_no': '12410001'},
        ],
        'currencies': [
          {'cur_no': '1', 'cur_name': 'ريال يمني'},
        ],
        'branches': [
          {'branch_no': 1, 'branch_name_ar': 'المركز', 'branch_name_en': 'Center'},
        ],
      });

      expect(reference.billTypes, hasLength(2));
      expect(reference.billTypes.first.value, 1);
      expect(reference.billTypes.first.label, 'نقدي');

      // خرائط الحسابات تُقرأ من نصوص المفاتيح والقيم معاً / keys and values may arrive as text
      expect(reference.revenueAccountFor(1), 41110001);
      expect(reference.revenueAccountFor(2), 41210001);
      expect(reference.returnAccountFor(1), 37110001);
      expect(reference.returnAccountFor(99), 0);

      expect(reference.maxLines, 150);
      expect(reference.stores.single.storeNo, 1);
      expect(reference.stores.single.invAccNo, 12410001);
      expect(reference.stores.single.label, 'المخزن الرئيسي');
      expect(reference.currencies.single.label, 'ريال يمني');
      expect(reference.branches.single.label, 'المركز');

      expect(reference.labelFor(1), 'نقدي');
      expect(reference.labelFor(2), 'آجل');
      // نوع غير مدرج يعود للتسمية الافتراضية / an unlisted type falls back to the default label
      expect(reference.labelFor(7), 'آجل');
    });

    test('missing or malformed sections never throw', () {
      final reference = SalesReference.fromJson(const {
        'bill_types': 'not-a-list',
        'revenue_accounts': 5,
        'stores': null,
      });

      expect(reference.billTypes, isEmpty);
      expect(reference.stores, isEmpty);
      expect(reference.currencies, isEmpty);
      expect(reference.revenueAccounts, isEmpty);
      // الحد الافتراضي كما يعرّفه الخادم / the server's default ceiling
      expect(reference.maxLines, 200);
    });
  });

  group('SalesDraftLine', () {
    test('derives gross, discount and net from qty, price and rate', () {
      const line = SalesDraftLine(
        sanfNo: 42,
        name: 'قماش',
        qty: 3,
        price: 1000,
        discountRate: 10,
        cap: 12,
      );

      expect(line.gross, 3000);
      expect(line.discount, 300);
      expect(line.net, 2700);
    });

    test('fromItem seeds price, cost and a safe carton capacity', () {
      const item = SalesItemOption(
        sanfNo: 7,
        sanfName: 'قميص',
        cap: 0,
        cost: 250,
        price: 400,
      );

      final line = SalesDraftLine.fromItem(item);

      expect(line.sanfNo, 7);
      expect(line.name, 'قميص');
      expect(line.qty, 1);
      expect(line.price, 400);
      expect(line.cost, 250);
      // سعة صفرية تُستبدل بواحد حتى لا يصبح القسمة على صفر / zero capacity becomes one
      expect(line.cap, 1);
      expect(item.label, 'قميص');
    });

    test('toJson omits empty optional values and keeps the essentials', () {
      const plain = SalesDraftLine(sanfNo: 9, name: 'حزام', qty: 2, price: 50);
      expect(plain.toJson(), {
        'sanf_no': 9,
        'qty': 2.0,
        'price': 50.0,
        // سعة الكرتون الافتراضية ١ تُرسل دائماً لأنها جزء من عقد الخادم
        // The default carton capacity of 1 is always sent — it is part of the server contract.
        'cap': 1.0,
      });

      const rich = SalesDraftLine(
        sanfNo: 9,
        name: 'حزام',
        qty: 2,
        price: 50,
        discountRate: 5,
        cost: 30,
        seqSales: 12,
        remarks: '  ملاحظة  ',
      );
      expect(rich.toJson(), {
        'sanf_no': 9,
        'qty': 2.0,
        'price': 50.0,
        'discount_rate': 5.0,
        'cap': 1.0,
        'cost': 30.0,
        'seq_sales': 12,
        'remarks': 'ملاحظة',
      });
    });

    test('copyWith replaces only the requested field', () {
      const line = SalesDraftLine(sanfNo: 3, name: 'بدلة', qty: 1, price: 1000);

      final updated = line.copyWith(qty: 4);

      expect(updated.qty, 4);
      expect(updated.sanfNo, 3);
      expect(updated.price, 1000);
      expect(updated.net, 4000);
    });
  });

  group('SalesDraftTotals', () {
    test('sums lines and adds the document-level discount', () {
      final totals = SalesDraftTotals.of(const [
        SalesDraftLine(sanfNo: 1, name: 'أ', qty: 2, price: 100),
        SalesDraftLine(sanfNo: 2, name: 'ب', qty: 1, price: 50, discountRate: 20),
      ], extra: 10);

      // 200 + 50 = 250 إجمالي، خصم السطر 10 + خصم المستند 10 = 20 / gross 250, discounts 20
      expect(totals.total, 250);
      expect(totals.discount, 20);
      expect(totals.net, 230);
      expect(totals.count, 2);
      expect(totals.netLabel, isNotEmpty);
    });

    test('never lets the discount exceed the gross or go negative', () {
      final over = SalesDraftTotals.of(const [
        SalesDraftLine(sanfNo: 1, name: 'أ', qty: 1, price: 100),
      ], extra: 500);
      expect(over.discount, 100);
      expect(over.net, 0);

      final negative = SalesDraftTotals.of(const [
        SalesDraftLine(sanfNo: 1, name: 'أ', qty: 1, price: 100),
      ], extra: -50);
      expect(negative.discount, 0);
      expect(negative.net, 100);
    });

    test('an empty document totals to zero', () {
      final totals = SalesDraftTotals.of(const []);
      expect(totals.total, 0);
      expect(totals.discount, 0);
      expect(totals.net, 0);
      expect(totals.count, 0);
    });
  });

  group('SalesWritePayload', () {
    test('formats the date as YYYY-MM-DD with zero padding', () {
      expect(SalesWritePayload.isoDate(DateTime(2026, 3, 7)), '2026-03-07');
      expect(SalesWritePayload.isoDate(DateTime(2026, 12, 31)), '2026-12-31');
    });

    test('sends only meaningful optional fields', () {
      final payload = SalesWritePayload(
        billType: 2,
        date: DateTime(2026, 11, 16),
        storeNo: 1,
        custNo: 0,
        custName: '  ',
        discount: 0,
        amountPaid: 0,
        curNo: 1,
        curPrice: 1,
        note: ' ملاحظة ',
        paymentMethod: 'نقدي',
        lines: const [
          SalesDraftLine(sanfNo: 5, name: 'قماش', qty: 2, price: 300),
        ],
      );

      final json = payload.toJson();

      expect(json['bill_type'], 2);
      expect(json['date'], '2026-11-16');
      expect(json['store_no'], 1);
      expect(json['cur_no'], 1);
      expect(json['cur_price'], 1.0);
      expect(json['note'], 'ملاحظة');
      expect(json['payment_method'], 'نقدي');
      expect(json['lines'], hasLength(1));

      // الحقول الصفرية أو الفارغة لا تُرسل أصلاً / zero and blank fields are never sent
      expect(json.containsKey('cust_no'), isFalse);
      expect(json.containsKey('cust_name'), isFalse);
      expect(json.containsKey('discount'), isFalse);
      expect(json.containsKey('amount_paid'), isFalse);
      expect(json.containsKey('acc_no'), isFalse);
      expect(json.containsKey('bill_no'), isFalse);
    });

    test('carries the source bill for a return', () {
      final payload = SalesWritePayload(
        billType: 1,
        date: DateTime(2026, 11, 16),
        storeNo: 2,
        billNo: 21382,
        billYear: 2026,
        lines: const [SalesDraftLine(sanfNo: 5, name: 'قماش')],
      );

      final json = payload.toJson();

      expect(json['bill_no'], 21382);
      expect(json['bill_year'], 2026);
    });
  });

  group('SalesWriteResult', () {
    test('reads an invoice identity', () {
      final result = SalesWriteResult.fromJson(const {
        'bill_no': '13063',
        'year': 2026,
        'manual_bill_no': '24800',
        'entry_no': 4202600001,
      });

      expect(result.number, 13063);
      expect(result.year, 2026);
      expect(result.manualNo, 24800);
      expect(result.entryNo, 4202600001);
    });

    test('reads a return identity', () {
      final result = SalesWriteResult.fromJson(const {
        'return_no': 3311,
        'year': '2026',
        'manual_return_no': 900,
      });

      expect(result.number, 3311);
      expect(result.year, 2026);
      expect(result.manualNo, 900);
      expect(result.entryNo, isNull);
    });
  });

  group('SalesCustomerOption', () {
    test('parses the lookup row and keeps the ledger account', () {
      final customer = SalesCustomerOption.fromJson(const {
        'cust_no': '15',
        'cust_name': 'خالد',
        'acc_no': 1100100015,
        'tel_no1': '777123456',
        'address': 'صنعاء',
      });

      expect(customer.custNo, 15);
      expect(customer.accNo, 1100100015);
      expect(customer.label, 'خالد');
      expect(customer.telNo1, '777123456');
    });

    test('falls back to a numbered label when the name is missing', () {
      const customer = SalesCustomerOption(custNo: 88);
      expect(customer.label, 'عميل 88');
    });
  });
}
