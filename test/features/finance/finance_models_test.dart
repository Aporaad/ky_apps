import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/utils/arabic_number_words.dart';
import 'package:ky_apps/features/finance/data/models/finance_form_models.dart';
import 'package:ky_apps/features/finance/data/models/finance_list_query.dart';
import 'package:ky_apps/features/finance/data/models/finance_parse.dart';
import 'package:ky_apps/features/finance/data/models/finance_reference_model.dart';
import 'package:ky_apps/features/finance/data/models/finance_search_result_model.dart';
import 'package:ky_apps/features/finance/data/models/journal_entry_model.dart';
import 'package:ky_apps/features/finance/data/models/voucher_model.dart';
import 'package:ky_apps/features/finance/data/repositories/finance_repository.dart';
import 'package:ky_apps/features/finance/presentation/utils/finance_document_fields.dart';

const cash = FinanceAccount(
  accNo: 12110001,
  accName: 'الصندوق',
  boxKind: 'cash',
);
const counter = FinanceAccount(accNo: 31110001, accName: 'الحساب المقابل');
const foreignCash = FinanceAccount(
  accNo: 12130001,
  accName: 'صندوق سعودي',
  curNo: 3,
  boxKind: 'cash',
);

Map<String, dynamic> entryFixture() => {
  'entry_no': '4260000042',
  'status': 'posted',
  'date': '2026-11-17',
  'details': 'ÎÇáÏ',
  'type_no': '1',
  'type_name': 'قيد يومية',
  'source_name': 'حسابات',
  'total': '385000',
  'lines_count': '2',
  'editable': 1,
  'lines': [
    {
      'acc_no': '12130001',
      'acc_name': 'صندوق سعودي',
      'cur_no': '3',
      'cur_name': 'ريال سعودي',
      'debit': '2750',
      'credit': '0',
      'price': '140',
      'seq_price': '4748',
      'local_debit': '385000',
      'local_credit': '0',
      'sub_details': 'ÎÇáÏ',
    },
    {
      'acc_no': '31110001',
      'acc_name': 'المقابل',
      'cur_no': '1',
      'debit': '0',
      'credit': '385000',
      'price': '1',
      'local_debit': '0',
      'local_credit': '385000',
    },
  ],
  'totals': {'debit': '385000', 'credit': '385000', 'difference': '0'},
  'audit': {'created_by_name': 'ÎÇáÏ', 'created_on': '2026-11-17 10:30'},
};

Map<String, dynamic> voucherFixture() => {
  'direction': 'payment',
  'source': 'cash',
  'no': '3655',
  'year': '2025',
  'entry_no': '2250003655',
  'date': '2025-12-31',
  'acc_no': '31110001',
  'acc_name': 'ÎÇáÏ',
  'amount': '100',
  'cur_no': '3',
  'cur_name': 'ريال سعودي',
  'editable': true,
  'is_multi': true,
  'lines_count': '3',
  'cur_price': '140',
  'details': 'صرف',
  'box': {'acc_no': '12130001', 'acc_name': 'صندوق سعودي', 'cur_no': '3'},
  'voucher_lines': [
    {
      'acc_no': '31110001',
      'acc_name': 'الأول',
      'amount': '40',
      'cust_no': '9',
      'cust_name': 'ÎÇáÏ',
    },
    {'acc_no': '31110002', 'acc_name': 'الثاني', 'amount': '60'},
  ],
  'entry': {
    'entry_no': '2250003655',
    'lines': [
      {'acc_no': '31110001', 'debit': '5600', 'price': '1'},
      {'acc_no': '31110002', 'debit': '8400', 'price': '1'},
      {
        'acc_no': '12130001',
        'credit': '100',
        'price': '140',
        'seq_price': '4748',
      },
    ],
  },
};

dynamic upperKeys(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value.map(
      (key, value) => MapEntry(key.toUpperCase(), upperKeys(value)),
    );
  }
  if (value is List) return value.map(upperKeys).toList();
  return value;
}

void main() {
  group('Oracle finance parsing', () {
    for (final uppercase in [false, true]) {
      test('entry parses numeric strings and Arabic, uppercase=$uppercase', () {
        final json = entryFixture();
        final detail = JournalEntryDetail.fromJson(
          uppercase ? upperKeys(json) : json,
        );
        expect(detail.summary.entryNo, 4260000042);
        expect(detail.summary.isEditable, isTrue);
        expect(detail.summary.details, 'خالد');
        expect(detail.lines.first.subDetails, 'خالد');
        expect(detail.audit.createdByName, 'خالد');
        expect(detail.totals.isBalanced, isTrue);
        expect(detail.lines.first.debit, 2750);
        expect(detail.lines.first.localDebit, 385000);
        expect(
          JournalEntryDetail.fromJson(detail.toJson()).toJson(),
          detail.toJson(),
        );
      });
      test(
        'voucher retains composite identity and foreign amounts, uppercase=$uppercase',
        () {
          final json = voucherFixture();
          final detail = VoucherDetail.fromJson(
            uppercase ? upperKeys(json) : json,
          );
          expect(detail.summary.key, (
            direction: VoucherDirection.payment,
            source: VoucherSource.cash,
            no: 3655,
            year: 2025,
          ));
          expect(detail.summary.isMulti, isTrue);
          expect(detail.summary.accName, 'خالد');
          expect(detail.seqPrice, 4748);
          expect(detail.lines.first.amount, 40);
          expect(detail.totals.debit, 14000);
          expect(detail.totals.isBalanced, isTrue);
          expect(detail.asEntry().lines, detail.entryLines);
          expect(
            VoucherDetail.fromJson(detail.toJson()).toJson(),
            detail.toJson(),
          );
        },
      );
    }
    test('malformed numbers and missing editability fail closed', () {
      expect(financeInt({'value': 'NaN'}, 'value'), isNull);
      expect(financeDouble({'VALUE': double.infinity}, 'value'), isNull);
      expect(financeInt({'value': '42.0'}, 'value'), 42);
      expect(financeBool({'value': '0'}, 'value'), isFalse);
      expect(JournalEntrySummary.fromJson({'type_no': 1}).isEditable, isFalse);
      expect(VoucherSummary.fromJson({}).isEditable, isFalse);
    });
    test('source entries and linked vouchers never acquire edit actions', () {
      expect(
        JournalEntrySummary.fromJson({
          ...entryFixture(),
          'type_no': 10,
        }).isEditable,
        isFalse,
      );
      expect(
        JournalEntrySummary.fromJson({
          ...entryFixture(),
          'type_no': 100,
        }).isClosing,
        isTrue,
      );
      expect(
        JournalEntrySummary.fromJson({
          ...entryFixture(),
          'voucher': {
            'direction': 'receipt',
            'source': 'bank',
            'no': 1,
            'year': 2026,
          },
        }).isEditable,
        isFalse,
      );
      expect(
        VoucherSummary.fromJson({
          ...voucherFixture(),
          'invoice_no': 12,
        }).isEditable,
        isFalse,
      );
      expect(
        VoucherSummary.fromJson({
          ...voucherFixture(),
          'bill_no': 12,
        }).isEditable,
        isFalse,
      );
    });
    test(
      'reference repairs names, loads defaults and refuses absent foreign rates',
      () {
        final data = FinanceReference.fromJson(
          upperKeys({
            'boxes': [
              {'acc_no': '12110001', 'acc_name': 'ÎÇáÏ', 'kind': 'cash'},
            ],
            'default_boxes': {'cash': '12110001', 'bank': '12210001'},
            'currencies': [
              {
                'cur_no': '3',
                'cur_name': 'ريال سعودي',
                'price': '140',
                'seq_price': '4748',
              },
            ],
            'entry_types': [
              {
                'no': '1',
                'name': 'يومية',
                'source': 'حسابات',
                'editable': true,
              },
            ],
          }),
        );
        expect(data.boxes.single.accName, 'خالد');
        expect(data.defaultCash, 12110001);
        expect(data.currency(3)?.hasValidRate, isTrue);
        expect(data.currency(2), isNull);
        expect(data.sources, ['حسابات']);
        expect(
          FinanceReference.fromJson(data.toJson()).toJson(),
          data.toJson(),
        );
      },
    );
    test('search results preserve voucher identities and temporary status', () {
      final voucher = FinanceSearchResult.fromJson(
        upperKeys({
          'kind': 'receipt',
          'source': 'bank',
          'no': '3',
          'year': '2026',
          'title': 'ÎÇáÏ',
        }),
      );
      expect(voucher.voucherKey, (
        direction: VoucherDirection.receipt,
        source: VoucherSource.bank,
        no: 3,
        year: 2026,
      ));
      expect(voucher.title, 'خالد');
      expect(
        FinanceSearchResult.fromJson({
          'kind': 'temp',
          'no': 4260000001,
        }).entryKey.status,
        EntryStatus.temp,
      );
      expect(
        FinanceSearchResult.fromJson({'kind': 'payment', 'no': 1}).voucherKey,
        isNull,
      );
    });
    test('formatters keep full numbers and finite values', () {
      expect(financeNumber(4260000042), '4,260,000,042');
      expect(financeNumber(-1234.5), '-1,234.5');
      expect(financeDisplayDate(DateTime(2026, 11, 7)), '07/11/2026');
      expect(financeNumber(double.nan), '—');
    });
  });

  group('entry form balance', () {
    EntryFormData form(
      List<EntryLineDraft> lines, {
      EntryFormMode mode = EntryFormMode.temp,
    }) => EntryFormData(
      mode: mode,
      date: DateTime(2026, 11, 17),
      details: 'تسوية',
      lines: lines,
    );
    test(
      'compares local equivalents and preserves historical price sequence',
      () {
        final data = EntryFormData.fromDetail(
          JournalEntryDetail.fromJson(entryFixture()),
        );
        expect(data.validationError, isNull);
        expect(data.totals.debit, 385000);
        expect(data.toJsonForApi()['lines'][0]['seq_price'], 4748);
        expect(data.toJsonForApi()['lines'][0]['debit'], 2750);
        expect(data.toJsonForApi()['lines'][1]['seq_price'], isNull);
      },
    );
    test('requires at least two valid exclusive debit/credit lines', () {
      const debit = EntryLineDraft(account: cash, debit: 100);
      const credit = EntryLineDraft(account: counter, credit: 100);
      expect(form([debit, credit]).validationError, isNull);
      expect(form([debit]).validationError, isNotNull);
      expect(
        form([debit, credit.copyWith(credit: 90)]).validationError,
        contains('غير متوازن'),
      );
      expect(
        form([debit.copyWith(credit: 100), credit]).validationError,
        contains('السطر 1'),
      );
      expect(
        form([debit.copyWith(debit: double.nan), credit]).validationError,
        isNotNull,
      );
      expect(
        form([debit.copyWith(debit: -100), credit]).validationError,
        isNotNull,
      );
    });
    test('foreign lines require an explicit valid rate', () {
      expect(
        const EntryLineDraft(account: foreignCash, debit: 1).validationError,
        contains('سعر'),
      );
      expect(
        const EntryLineDraft(
          account: foreignCash,
          debit: 1,
          price: 140,
          seqPrice: 4748,
        ).validationError,
        isNull,
      );
    });
    test(
      'one-cent tolerance mirrors server rounding and never accepts two cents',
      () {
        expect(
          form(const [
            EntryLineDraft(account: cash, debit: 100),
            EntryLineDraft(account: counter, credit: 99.99),
          ]).validationError,
          isNull,
        );
        expect(
          form(const [
            EntryLineDraft(account: cash, debit: 100),
            EntryLineDraft(account: counter, credit: 99.98),
          ]).validationError,
          isNotNull,
        );
      },
    );
    test(
      'closing is posted directly, and temporary stays a separate API payload',
      () {
        const lines = [
          EntryLineDraft(account: cash, debit: 1),
          EntryLineDraft(account: counter, credit: 1),
        ];
        final closing = form(lines, mode: EntryFormMode.closing);
        expect(closing.mode.status, EntryStatus.posted);
        expect(closing.toJsonForApi()['kind'], 'closing');
        expect(closing.toJsonForApi().containsKey('periodic'), isFalse);
        expect(form(lines).toJsonForApi().containsKey('kind'), isFalse);
      },
    );
    test(
      'nullable copyWith can clear account, customer and price without stale values',
      () {
        const line = EntryLineDraft(
          account: foreignCash,
          debit: 1,
          custNo: 5,
          seqPrice: 4748,
        );
        final cleared = line.copyWith(
          account: () => null,
          custNo: () => null,
          seqPrice: () => null,
        );
        expect(cleared.account, isNull);
        expect(cleared.custNo, isNull);
        expect(cleared.seqPrice, isNull);
      },
    );
  });

  group('voucher form', () {
    test(
      'editing preserves counterpart currency amounts and historical FX',
      () {
        final data = VoucherFormData.fromDetail(
          VoucherDetail.fromJson(voucherFixture()),
        );
        expect(data.validationError, isNull);
        expect(data.total, 100);
        expect(data.price, 140);
        expect(data.seqPrice, 4748);
        expect(data.toJsonForApi()['lines'][0]['amount'], 40);
        expect(data.amountWords, 'مائة ريال سعودي');
      },
    );
    test('rejects cross-foreign currencies and zero amounts', () {
      VoucherFormData data(VoucherLineDraft line) => VoucherFormData(
        direction: VoucherDirection.receipt,
        source: VoucherSource.cash,
        date: DateTime(2026),
        details: 'قبض',
        box: cash,
        lines: [line],
      );
      expect(
        data(
          const VoucherLineDraft(account: foreignCash, amount: 10),
        ).validationError,
        contains('عملة'),
      );
      expect(
        data(
          const VoucherLineDraft(account: counter, amount: 0),
        ).validationError,
        contains('موجب'),
      );
      expect(
        data(const VoucherLineDraft(account: cash, amount: 10)).validationError,
        contains('المقابل'),
      );
    });
    test('bank requires cheque number and serializes bank-only fields', () {
      const bank = FinanceAccount(
        accNo: 12210001,
        accName: 'البنك',
        boxKind: 'bank',
      );
      VoucherFormData data(String cheque) => VoucherFormData(
        direction: VoucherDirection.payment,
        source: VoucherSource.bank,
        date: DateTime(2026),
        details: 'صرف',
        box: bank,
        cheqNo: cheque,
        lines: const [VoucherLineDraft(account: counter, amount: 10)],
      );
      expect(data('').validationError, contains('رقم الحوالة'));
      expect(data('BANK-42').validationError, isNull);
      expect(data('BANK-42').toJsonForApi()['cheq_date'], '2026-01-01');
      expect(data('BANK-42').toJsonForApi().containsKey('manual_no'), isFalse);
    });
  });

  test('query serializes filters and validates text search ranges', () {
    final filters = FinanceFilters(
      fromDate: DateTime(2026, 1, 1),
      toDate: DateTime(2026, 2, 1),
      types: {100, 1},
      accNo: 12310000,
      minAmount: 100,
      maxAmount: 500,
      mine: true,
      linked: false,
    );
    final query = FinanceListQuery(
      search: '  خالد  ',
      filters: filters,
      sort: FinanceSortField.amount,
      descending: false,
    ).toQuery(page: 2);
    expect(query['types[]'], [1, 100]);
    expect(query['search'], 'خالد');
    expect(query['linked'], 0);
    expect(query['dir'], 'asc');
    expect(FinanceSearchQuery(query: 'خالد').validationError, isNotNull);
    expect(FinanceSearchQuery(query: '4260000001').validationError, isNull);
    expect(
      FinanceSearchQuery(
        query: 'خالد',
        fromDate: DateTime(2026),
        toDate: DateTime(2026, 12),
      ).validationError,
      isNull,
    );
  });

  test('filter date validation compares the serialized calendar days', () {
    final sameDay = FinanceFilters(
      fromDate: DateTime(2026, 11, 17, 19),
      toDate: DateTime(2026, 11, 17),
    );
    expect(sameDay.validationError, isNull);
    expect(sameDay.toQuery()['from_date'], sameDay.toQuery()['to_date']);
    expect(
      FinanceFilters(
        fromDate: DateTime(2026, 11, 18),
        toDate: DateTime(2026, 11, 17, 23),
      ).validationError,
      isNotNull,
    );
    expect(
      const FinanceFilters(minAmount: double.nan).validationError,
      isNotNull,
    );
    expect(
      const FinanceFilters(minAmount: 20, maxAmount: 10).validationError,
      isNotNull,
    );
  });

  test(
    'tafkeet matches the server fixed cases without changing the shared utility',
    () {
      expect(
        ArabicNumberWords.amount(0, currency: 'ريال يمني'),
        'صفر ريال يمني',
      );
      expect(
        ArabicNumberWords.amount(1000, currency: 'ريال يمني'),
        'ألف ريال يمني',
      );
      expect(
        ArabicNumberWords.amount(2500, currency: 'ريال يمني'),
        'ألفان و خمسمائة ريال يمني',
      );
    },
  );

  group('finance document fields', () {
    test('the entry has no state or type field and its money is one line', () {
      final detail = JournalEntryDetail.fromJson(entryFixture());
      final fields = financeEntryFields(detail);
      final labels = fields.map((field) => field.label).toList();

      // الحقول المحذوفة نهائياً: الحالة ونوع القيد/السند
      expect(labels, isNot(contains('الحالة')));
      expect(labels, isNot(contains('نوع القيد')));
      expect(labels, isNot(contains('نوع السند')));
      // وحقول حُذفت سابقاً ولا تعود
      expect(labels, isNot(contains('عدد السطور')));
      expect(labels, isNot(contains('عدد الحسابات')));
      expect(labels, isNot(contains('الفرع')));
      expect(labels, isNot(contains('التاريخ')));
      expect(labels, isNot(contains('المصدر')));
      // البيان صف وحيد ممدود على عرض المستند
      expect(labels, contains('البيان'));
      expect(fields.last.fullLine, isTrue);

      // الخلاصة سطر واحد: إجمالي القيد لا مجاميع مدينة ودائنة
      final summary = financeEntrySummary(detail);
      expect(summary.label, 'إجمالي القيد');
      expect(summary.value, financeNumber(detail.totals.debit));
      expect(summary.words, detail.amountWords);

      // شريط التعريف: التاريخ والمصدر فقط — لا حالة
      final identity = financeEntryIdentity(detail).map((row) => row.$1);
      expect(identity, contains('التاريخ'));
      expect(identity, contains('المصدر'));
      expect(identity, isNot(contains('الحالة')));
    });

    test('the voucher names its party by template and keeps no type field', () {
      final detail = VoucherDetail.fromJson(voucherFixture());
      final voucherLabels = financeVoucherFields(
        detail,
        FinanceDocumentTemplate.voucher,
      ).map((field) => field.label);

      expect(
        voucherLabels,
        contains(
          detail.summary.key.direction == VoucherDirection.receipt
              ? 'استلمنا من'
              : 'صُرف إلى',
        ),
      );
      expect(voucherLabels, contains('البيان'));
      expect(voucherLabels, isNot(contains('نوع السند')));
      expect(voucherLabels, isNot(contains('الحالة')));
      expect(voucherLabels, isNot(contains('عدد الحسابات')));

      // قالب القيد محاسبي: الحساب المقابل لا صيغة المستلم
      final ledgerLabels = financeVoucherFields(
        detail,
        FinanceDocumentTemplate.entry,
      ).map((field) => field.label);
      expect(ledgerLabels, contains('الحساب'));
      expect(ledgerLabels, isNot(contains('صُرف إلى')));

      // خلاصة واحدة لكل قالب، ونصّها كتابةً
      final voucherSummary = financeVoucherSummary(
        detail,
        FinanceDocumentTemplate.voucher,
      );
      expect(voucherSummary.label, 'إجمالي السند');
      expect(voucherSummary.value, financeNumber(detail.summary.amount));
      expect(
        financeVoucherSummary(detail, FinanceDocumentTemplate.entry).label,
        'إجمالي القيد',
      );

      // سطر تعريف السند يحمل رقم القيد ولا يحمل نوع السند
      final identity = financeVoucherIdentity(
        detail,
        FinanceDocumentTemplate.voucher,
      ).map((row) => row.$1);
      expect(identity, contains('رقم القيد'));
      expect(identity, isNot(contains('نوع السند')));
    });

    test('empty fields vanish instead of printing dashes', () {
      const blank = FinanceDocField('الهاتف', '');
      const dash = FinanceDocField('المصدر', '—');
      expect(blank.isEmpty, isTrue);
      expect(dash.isEmpty, isTrue);
      expect(const FinanceDocField('البيان', '   ').isEmpty, isTrue);
      expect(visibleFinanceFields([blank, dash]), isEmpty);
      expect(const FinanceDocField('المبلغ', '150').isEmpty, isFalse);
      expect(
        visibleFinanceFields([blank, const FinanceDocField('المبلغ', '150')]),
        hasLength(1),
      );
    });

    test('titles never repeat the number that belongs to the heading', () {
      final entry = JournalEntryDetail.fromJson(entryFixture());
      expect(
        financeEntryDocumentTitle(entry.summary),
        startsWith('قيد يومية رقم '),
      );
      expect(financeEntryTitle(entry.summary), 'قيد يومية');

      final voucher = VoucherDetail.fromJson(voucherFixture());
      expect(
        financeVoucherDocumentTitle(voucher.summary),
        allOf(startsWith('سند'), contains('رقم ')),
      );
      // السند كما يُشار إليه من قيده: نوعه برقمه وسنته
      expect(
        financeVoucherLinkLabel(voucher.summary.key),
        contains('/${voucher.summary.key.year}'),
      );
    });
  });
}
