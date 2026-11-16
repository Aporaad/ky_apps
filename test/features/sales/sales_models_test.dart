import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/sales/data/models/sales_filter_options_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_detail_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_invoice_summary_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_report_model.dart';
import 'package:ky_apps/features/sales/data/models/sales_return_model.dart';

/// اختبارات نماذج المبيعات — قراءة متسامحة من صفوف أوراكل/الخادم.
/// Sales model tests — the defensive reads over server rows.
void main() {
  group('SalesInvoiceSummary', () {
    test('parses snake_case server rows and derives the composite key', () {
      final s = SalesInvoiceSummary.fromJson(const {
        'bill_no': 13063,
        'year': 2024,
        'manual_bill_no': '24731',
        'date': '2024-05-29',
        'cust_name': 'مبيعات نقدية',
        'net': '250',
        'amount_paid': null,
        'remaining': '250',
        'payment_status': 'unpaid',
        'items_count': 0,
      });

      expect(s.billNo, 13063);
      expect(s.year, 2024);
      expect(s.key, const SalesBillKey(billNo: 13063, year: 2024));
      expect(s.referenceLabel, '13063 / 2024');
      // الرقم قد يصل نصاً — يُقرأ رقمياً
      expect(s.manualBillNo, 24731);
      expect(s.net, 250);
      expect(s.paymentStatus, SalesPaymentStatus.unpaid);
      expect(s.custName, 'مبيعات نقدية');
    });

    test('NET is gross, never a balance — remaining is a separate field', () {
      const json = {
        'bill_no': 1,
        'year': 2026,
        'net': 1000,
        'amount_paid': 400,
        'remaining': 600,
        'payment_status': 'partial',
      };
      final s = SalesInvoiceSummary.fromJson(json);
      expect(s.net, 1000);
      expect(s.remaining, 600);
      expect(s.paymentStatus, SalesPaymentStatus.partial);
      expect(s.paymentStatus?.label, 'جزئية');
    });

    test('an unknown payment_status key falls back to null', () {
      final s = SalesInvoiceSummary.fromJson(const {
        'bill_no': 1,
        'year': 2026,
        'payment_status': 'weird',
      });
      expect(s.paymentStatus, isNull);
    });
  });

  group('SalesInvoiceDetail', () {
    test('reads the header and the item lines', () {
      final d = SalesInvoiceDetail.fromJson(const {
        'bill_no': 10,
        'year': 2025,
        'cust_name': 'خالد',
        'cur_name': 'يمني',
        'net': 500.0,
        'amount_paid': 500.0,
        'payment_status': 'paid',
        'details': [
          {'seq': 1, 'sanf_name': 'قماش', 'qty': '2', 'price': 100, 'total': 200},
          {'seq': 2, 'sanf_name': 'إكسسوار', 'qty': 3, 'price': 100, 'total': 300},
        ],
      });

      expect(d.referenceLabel, '10 / 2025');
      expect(d.currencyLabel, 'يمني');
      expect(d.paymentStatus, SalesPaymentStatus.paid);
      expect(d.lines, hasLength(2));
      expect(d.lines.first.name, 'قماش');
      expect(d.lines.first.qty, 2);
      expect(d.lines.last.totalLabel, '300');
    });
  });

  group('SalesReturnDetail', () {
    test('links back to the origin bill', () {
      final d = SalesReturnDetail.fromJson(const {
        'return_no': 343,
        'year': 2026,
        'bill_no': 21382,
        'bill_year': 2026,
        'cust_name': 'مبيعات نقدية',
        'net': 10000,
        'details': [
          {'seq': 1, 'sanf_name': 'صنف', 'qty': 1, 'total': 10000},
        ],
      });
      expect(d.originLabel, '21382 / 2026');
      expect(d.lines, hasLength(1));
      expect(d.net, 10000);
    });
  });

  group('SalesFilterOptions', () {
    test('reads distinct numeric facets tolerantly', () {
      final o = SalesFilterOptions.fromJson(const {
        'years': ['2026', 2025, null],
        'branches': [1, 2],
        'bill_types': [1, 2, 3],
        'payment_methods': ['1-تحويل داخلي', '', '3-صك'],
      });
      expect(o.years, [2026, 2025]);
      expect(o.branches, [1, 2]);
      expect(o.billTypes, [1, 2, 3]);
      expect(o.paymentMethods, ['1-تحويل داخلي', '3-صك']);
    });
  });

  group('SalesReport', () {
    test('parses the summary and slices', () {
      final r = SalesReport.fromJson(const {
        'summary': {
          'bills_count': 20491,
          'returns_count': 707,
          'net': 338139895.78,
          'remaining': 210516146.7,
          'net_after_returns': 319011547.78,
        },
        'by_status': [
          {'status': 'paid', 'count': 100, 'amount': 5000},
          {'status': 'unpaid', 'count': 5, 'amount': 100},
        ],
        'by_month': [
          {'month': '2024-01', 'count': 10, 'amount': 1000},
        ],
        'rows': [
          {'bill_no': 1, 'year': 2024, 'cust_name': 'زبون', 'net': 100, 'remaining': 50, 'payment_status': 'partial'},
        ],
      });
      expect(r.summary.billsCount, 20491);
      expect(r.summary.net, closeTo(338139895.78, 0.01));
      expect(r.byStatus.first.key, 'مدفوعة'); // يُسمّى بالعربية عبر SalesPaymentStatus
      expect(r.byStatus.last.key, 'غير مدفوعة');
      expect(r.byMonth.first.key, '2024-01');
      expect(r.rows, hasLength(1));
      expect(r.rows.first.paymentStatus, SalesPaymentStatus.partial);
    });
  });

  group('SalesSortField enums', () {
    test('fall back to date for an unknown key', () {
      expect(SalesInvoiceSortField.fromKey('nope'), SalesInvoiceSortField.date);
      expect(SalesReturnSortField.fromKey('net'), SalesReturnSortField.net);
    });
  });
}
