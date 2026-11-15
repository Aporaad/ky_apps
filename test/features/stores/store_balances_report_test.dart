import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/stores/data/models/report_model.dart';
import 'package:ky_apps/features/stores/presentation/utils/report_columns.dart';
import 'package:ky_apps/features/stores/presentation/utils/report_totals.dart';
import 'package:ky_apps/features/stores/presentation/widgets/store_ui.dart';

/// كشف أرصدة المخازن — معطياته وأعمدته ومجاميعه
/// The store balances statement — its parameters, columns and totals.
///
/// ── ما يحرسه هذا الملف: صيغة الاستعلام المرسلة للخادم (لا تاريخ وهمي، ولا قائمة فارغة
///    تُرسل كقيد)، وتواريخ المرجع الجاهزة، وأعمدة كل مستوى تجميع، ومجاميع الصفوف — فالشاشة
///    والطباعة والملف يقرؤون كلهم من هذه الطبقة الواحدة.
/// ── What this file guards: the query sent to the server (no phantom date, no empty list
///    sent as a constraint), the ready as-of dates, each grouping level's columns, and the
///    totals row — screen, print and file all read from this one layer.
void main() {
  // ─────────────────── التاريخ المرجعي ───────────────────
  group('BalanceFilter as-of dates', () {
    test('none means the current balance with no date at all', () {
      const filter = BalanceFilter();

      expect(filter.asOfDate, isNull);
      expect(filter.asOfText, isNull);
      expect(filter.isHistorical, isFalse);
    });

    test('monthEnd lands on the last day of the previous month', () {
      final filter = BalanceFilter(asOf: BalanceAsOf.monthEnd);
      final now = DateTime.now();
      final expected =
          DateTime(now.year, now.month, 1).subtract(const Duration(days: 1));

      expect(filter.asOfDate, expected);
      expect(filter.asOfText, StoreFormat.date(expected));
      expect(filter.isHistorical, isTrue);
    });

    test('yearEnd lands on 31 December of the previous year', () {
      final filter = BalanceFilter(asOf: BalanceAsOf.yearEnd);
      final now = DateTime.now();

      expect(filter.asOfDate, DateTime(now.year - 1, 12, 31));
      expect(filter.isHistorical, isTrue);
    });

    test('custom without a saved date falls back to the current balance', () {
      // المستخدم اختار «مخصص» ثم ألغى المنتقي بلا تاريخ: قراره يعود «رصيد حالي»
      // لا كشف بتاريخ وهمي يخفي مقياساً
      // The user chose custom then dismissed the picker with no date: the choice falls back
      // to the current balance, never a statement with a phantom date hiding a constraint.
      const filter = BalanceFilter(asOf: BalanceAsOf.custom);

      expect(filter.asOfDate, isNull);
      expect(filter.isHistorical, isFalse);
    });

    test('today and yesterday are historical, built from midnight today', () {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      expect(
        BalanceFilter(asOf: BalanceAsOf.today).asOfDate,
        today,
      );
      expect(
        BalanceFilter(asOf: BalanceAsOf.yesterday).asOfDate,
        today.subtract(const Duration(days: 1)),
      );
    });
  });

  // ─────────────────── صيغة الاستعلام ───────────────────
  group('BalanceFilter.toQuery', () {
    test('the current balance sends its defaults and nothing else', () {
      const filter = BalanceFilter();

      expect(filter.toQuery(), <String, dynamic>{
        'group_by': 'item*store',
        'sort': 'item',
        'dir': 'asc',
        'only': 'all',
      });
    });

    test('a historical statement carries its date and comma-joined lists', () {
      final filter = BalanceFilter(
        asOf: BalanceAsOf.custom,
        customAsOf: DateTime(2026, 10, 31),
        storeNos: const [1, 3],
        groupNos: const [2],
        itemTypeNos: const [7, 9],
        catNo: 4,
        only: BalanceClass.negative,
        groupBy: BalanceGroupBy.mainGroup,
        sort: BalanceSort.qty,
        sortDir: 'desc',
        search: ' خالد ',
      );

      expect(filter.toQuery(), <String, dynamic>{
        'group_by': 'group',
        'sort': 'qty',
        'dir': 'desc',
        'only': 'negative',
        'as_of': '2026-10-31',
        'store_nos': '1,3',
        'group_nos': '2',
        'item_type_nos': '7,9',
        'cat_no': 4,
        'search': 'خالد',
      });
    });
  });

  test('copyWith clears only what its clear flags name', () {
    final filter = BalanceFilter(
      asOf: BalanceAsOf.custom,
      customAsOf: DateTime(2026, 10, 31),
      catNo: 4,
      only: BalanceClass.negative,
    );

    // مسح الفئة لا يمسّ التاريخ المخصص
    // Clearing the category never touches the custom date.
    final clearedCat = filter.copyWith(clearCat: true);

    expect(clearedCat.catNo, isNull);
    expect(clearedCat.customAsOf, DateTime(2026, 10, 31));
    expect(clearedCat.asOf, BalanceAsOf.custom);

    // إلغاء التاريخ المخصص يمسح قيمته مع الخيار
    // Dropping the custom choice clears its saved date with it.
    final clearedDate = filter.copyWith(
      asOf: BalanceAsOf.none,
      clearCustomAsOf: true,
    );

    expect(clearedDate.asOf, BalanceAsOf.none);
    expect(clearedDate.customAsOf, isNull);
    expect(clearedDate.isHistorical, isFalse);
  });

  test('fromJson reads either key case and Oracle string numbers', () {
    final row = StockBalanceRow.fromJson(const {
      'I_CODE': 1991,
      'part_no': '20101002',
      'ITEM_NAME': 'قماش خالد',
      'UOM_CODE': 'متر',
      'inv_id': 1,
      'INVNAME': 'المحل الرئيسي',
      'QTY': '-3.5',
      'COST': '6100',
      'value': '-21350',
      'GROUPNO': 2,
      'GROUP_NAME': 'أقمشة',
      'TYPE_NO': 7,
      'TYPE_NAME': 'ملون',
      'CAT': 'اليمن',
    });

    expect(row.sanfNo, 1991);
    expect(row.partNo, '20101002');
    expect(row.storeNo, 1);
    expect(row.groupNo, 2);
    expect(row.typeNo, 7);
    // الكمية السالبة تصل نصاً من أوراكل وتخرج رقماً سالباً حقيقياً
    // A negative quantity arrives as Oracle text and leaves a real negative number.
    expect(row.qty, -3.5);
    expect(row.isNegative, isTrue);
    expect(row.value, -21350);
  });

  // ─────────────────── أعمدة المستويات ───────────────────
  group('ReportColumns.balances', () {
    test('the item × store level opens on the item and store columns', () {
      final defaults = ReportColumns.defaultIds(
        ReportColumns.balances(BalanceGroupBy.itemStore),
      );

      expect(defaults, ['no', 'part', 'item', 'unit', 'store', 'qty', 'value']);
    });

    test('the store level drops the item columns and keeps the store', () {
      final defaults = ReportColumns.defaultIds(
        ReportColumns.balances(BalanceGroupBy.store),
      );

      expect(defaults, ['no', 'store', 'qty', 'value']);
    });

    test('the main-group level reads the group, never the item', () {
      final defaults = ReportColumns.defaultIds(
        ReportColumns.balances(BalanceGroupBy.mainGroup),
      );

      expect(defaults, ['no', 'group', 'qty', 'value']);
    });

    test('the category level reads the category column by default', () {
      final defaults = ReportColumns.defaultIds(
        ReportColumns.balances(BalanceGroupBy.category),
      );

      expect(defaults, ['no', 'category', 'qty', 'value']);
    });

    test('cost stays available on request but never opens by default', () {
      // التكلفة سعر وحدة لا مجموع له معنى، فتبقى خارج الافتراضي وداخل «كل الأعمدة»
      // Cost is a unit price with no meaningful total — off by default, still under "all".
      final template = ReportColumns.balances(BalanceGroupBy.itemStore);
      final cost = template.firstWhere((column) => column.id == 'cost');

      expect(cost.defaultOn, isFalse);
      expect(ReportColumns.allIds(template), contains('cost'));
    });

    test('every level always carries the quantity and value columns', () {
      for (final level in BalanceGroupBy.values) {
        final defaults = ReportColumns.defaultIds(
          ReportColumns.balances(level),
        );

        expect(defaults, contains('qty'), reason: 'مستوى ${level.label}');
        expect(defaults, contains('value'), reason: 'مستوى ${level.label}');
        expect(defaults, contains('no'), reason: 'مستوى ${level.label}');
      }
    });

    test('readers turn a row into the same text the screen draws', () {
      const row = StockBalanceRow(
        sanfNo: 1991,
        partNo: '20101002',
        itemName: 'قماش خالد',
        uomCode: 'متر',
        storeNo: 1,
        storeName: 'المحل الرئيسي',
        qty: -3.5,
        cost: 6100,
        value: -21350,
        groupNo: 2,
        groupName: 'أقمشة',
        typeNo: 7,
        typeName: 'ملون',
        category: 'اليمن',
      );

      final columns = ReportColumns.balances(BalanceGroupBy.itemStore);

      String text(String id) =>
          columns.firstWhere((column) => column.id == id).read(row, 0);

      expect(text('no'), '1');
      expect(text('part'), '20101002');
      expect(text('item'), 'قماش خالد');
      expect(text('unit'), 'متر');
      expect(text('store'), 'المحل الرئيسي');
      expect(text('group'), 'أقمشة');
      expect(text('sub'), 'ملون');
      expect(text('category'), 'اليمن');
      // الكمية السالبة رقم حقيقي لا شرطة: الصفر نفسه رصيد لا فراغ
      // A negative quantity is a real figure, not a dash; zero is a balance too.
      expect(text('qty'), '-3.5');
      expect(text('cost'), '6,100.00');
      expect(text('value'), '-21,350.00');
    });
  });

  test('ordered keeps the user\'s sequence, not the template\'s', () {
    final template = ReportColumns.balances(BalanceGroupBy.itemStore);

    final ordered = ReportColumns.ordered(template, const ['qty', 'item']);

    expect([for (final column in ordered) column.id], ['qty', 'item']);
  });

  test('hiding every column brings the defaults back', () {
    final template = ReportColumns.balances(BalanceGroupBy.itemStore);

    final visible = ReportColumns.visible(template, <String>{});

    expect(
      ReportColumns.allIds(visible),
      ReportColumns.defaultIds(template),
    );
  });

  // ─────────────────── المجاميع ───────────────────
  test('totals carry the row count, the quantity sum and the value sum', () {
    final totals = ReportTotals.balances(const [
      StockBalanceRow(sanfNo: 1, qty: 4, value: 100),
      StockBalanceRow(sanfNo: 2, qty: -1.5, value: -40.25),
      // رصيد الصفر سطر حقيقي يُعدّ ولا يغيّر المجاميع
      // A zero balance is a real row: it counts and changes nothing.
      StockBalanceRow(sanfNo: 3, qty: 0, value: 0),
    ]);

    expect(totals['no'], '3');
    expect(totals['qty'], '2.5');
    expect(totals['value'], '59.75');
  });

  test('totals of an empty statement keep the keys, not garbage', () {
    final totals = ReportTotals.balances(const []);

    expect(totals['no'], '0');
    expect(totals['qty'], '0');
    expect(totals['value'], '0.00');
  });
}
