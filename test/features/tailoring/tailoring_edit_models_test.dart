import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_summary_model.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_edit_models.dart';

Map<String, dynamic> _snapshotJson() => {
  'identity': {
    'bill_no': '22207',
    'year': '2026',
    'manual_bill_no': '15463',
    'ohid': '262115463',
    'entry_no': '9001',
    'date': '2026-11-01',
    'bill_type': '1',
    'bill_kind': '2',
    'branch_no': '1',
  },
  'customer': {
    'cust_no': '1784',
    'cust_name': 'خالد سالم',
    'acc_no': '12311783',
    'tel1': '776023621',
  },
  'header': {
    'cust_no': '1784',
    'cust_name': 'خالد سالم',
    'tel_no1': '776023621',
    'address': 'صنعاء',
    'ref_no': 'REF-1',
    'details': 'فاتورة تفصيل',
    'permanent_cust': '1',
    'urgent': '0',
    'measurements_by': 'محمد السريحي',
    'cust_known': '1',
  },
  'finance': {
    'gross': '1000',
    'line_discount': '50',
    'discount': '100',
    'discount_rate': '10',
    'total': '850',
    'net': '650',
    'paid': '200',
    'remaining': '650',
    'acc_no': '12311783',
    'acc_no1': '41210001',
    'acc_no2': '12110001',
    'cur_no': '1',
    'cur_price': '1',
    'cur_no1': '1',
    'cur_price1': '1',
    'select1': '1',
    'transfer_no': 'TR-1',
    'transfer_through': 'حوالة',
  },
  'models': [
    {
      'seq_no': '41',
      'ohid': '262115463',
      'ohdid': '2621154631',
      'family': '1',
      'beneficiary': 'خالد',
      'measurements': {'l1': '58', 'l5': '22'},
      'specs': {
        'button_type': 'طقطق',
        'button_no': '4',
        'hegazi_type': 'عادي',
        'tipper_type': 'A',
      },
      'pieces': [
        {
          'seq_no1': '71',
          'seq_no': '41',
          'ohdid': '26211546311',
          'sanf_no': '5',
          'sanf_dno': '9',
          'cloth_name': 'قماش أسود',
          'cloth_type': 'عرضين',
          'price': '1000',
          'button_no': '4',
          'from_store': '1',
        },
      ],
    },
  ],
  'capability': {
    'mode': 'financial_safe',
    'cutting_handover_reached': true,
    'financial_editable': true,
    'reasons': ['cutting_handover_reached'],
    'locked_groups': ['models', 'fabric_identity'],
  },
  'revision': List.filled(64, 'a').join(),
};

void main() {
  test('edit capability keeps finance editable after cutting handover', () {
    final capability = TailoringEditCapability.fromJson({
      'mode': 'financial_safe',
      'cutting_handover_reached': '1',
      'financial_editable': '1',
      'locked_groups': ['models'],
    });

    expect(capability.isFinancialSafe, isTrue);
    expect(capability.locksContent, isTrue);
    expect(capability.financialEditable, isTrue);
  });

  test('snapshot conversion preserves server model and piece identities', () {
    final snapshot = TailoringEditSnapshot.fromJson(_snapshotJson());
    final draft = snapshot.models.single.toDraft();

    expect(draft.serverSeqNo, 41);
    expect(draft.serverOhdId, 2621154631);
    expect(draft.pieces.single.serverSeqNo1, 71);
    expect(draft.pieces.single.price, 1000);
    expect(draft.pieces.single.buttonNo, '4');
    expect(draft.specs.hegaziType, 'عادي');
    expect(draft.specs.tipperType, 'A');
    expect(draft.measurements.textOf('l1'), '58');
  });

  test('financial values parse Oracle strings without display separators', () {
    final snapshot = TailoringEditSnapshot.fromJson(_snapshotJson());

    expect(snapshot.finance.total, 850);
    expect(snapshot.finance.paid, 200);
    expect(snapshot.finance.remaining, 650);
    expect(snapshot.finance.accNo, 12311783);
    expect(snapshot.finance.accNo1, 41210001);
    expect(snapshot.finance.accNo2, 12110001);
  });

  test('edit list summary carries capability and payment state', () {
    final summary = CuttingBillSummary.fromJson({
      'bill_no': '22207',
      'year': '2026',
      'total': '850',
      'paid': '200',
      'remaining': '650',
      'capability': {
        'mode': 'financial_safe',
        'financial_editable': true,
        'reasons': ['cutting_handover_reached'],
      },
    });

    expect(summary.editMode, TailoringEditMode.financialSafe);
    expect(summary.financialEditable, isTrue);
    expect(summary.editReasons, contains('cutting_handover_reached'));
  });

  test('edit page reads envelope metadata and list rows', () {
    final page = TailoringEditPage.fromJson({
      'data': [
        {
          'bill_no': '22207',
          'year': '2026',
          'capability': {'mode': 'full', 'financial_editable': true},
        },
      ],
      'meta': {'total': '1', 'page': '2', 'limit': '20', 'pages': '3'},
    });

    expect(page.items, hasLength(1));
    expect(page.total, 1);
    expect(page.page, 2);
    expect(page.limit, 20);
    expect(page.pages, 3);
  });
}
