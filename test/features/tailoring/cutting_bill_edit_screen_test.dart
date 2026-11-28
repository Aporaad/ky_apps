import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/tailoring/data/models/cutting_bill_summary_model.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_edit_models.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_create_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/create_invoice_screen.dart';

class _EditAdapter implements HttpClientAdapter {
  _EditAdapter(this.bodies);

  final List<Map<String, dynamic>> bodies;
  final List<RequestOptions> captured = [];
  final List<Map<String, dynamic>> writeBodies = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    captured.add(options);
    if (options.method != 'GET' && options.data is Map) {
      writeBodies.add(Map<String, dynamic>.from(options.data as Map));
    }
    final index = captured.length - 1;
    return ResponseBody.fromString(
      jsonEncode(index < bodies.length ? bodies[index] : bodies.last),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> _snapshot() => {
  'success': true,
  'data': {
    'identity': {
      'bill_no': '22207',
      'year': '2026',
      'manual_bill_no': '15463',
      'ohid': '262115463',
      'entry_no': '9001',
      'date': '2026-11-01',
      'bill_kind': '1',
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
      'details': 'فاتورة تفصيل',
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
    },
    'models': [
      {
        'seq_no': '41',
        'ohdid': '2621154631',
        'family': '1',
        'measurements': {'l1': '58', 'l5': '22'},
        'specs': {'button_type': 'طقطق'},
        'pieces': [
          {
            'seq_no1': '71',
            'seq_no': '41',
            'sanf_no': '5',
            'sanf_dno': '9',
            'cloth_name': 'قماش أسود',
            'cloth_type': 'عرضين',
            'price': '1000',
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
      'locked_groups': ['models', 'fabric_identity', 'piece_structure'],
    },
    'revision': List.filled(64, 'a').join(),
  },
};

Finder _fieldWithText(String text) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.controller?.text == text,
);

Map<String, dynamic> _reference() => {
  'success': true,
  'data': {
    'model_families': [
      {'value': '1', 'label': 'قطري'},
    ],
    'accounts': {
      'credit': [
        {'acc_no': '41210001', 'name': 'مبيعات'},
      ],
      'cash': [
        {'acc_no': '12110001', 'name': 'الصندوق'},
      ],
    },
  },
};

Future<void> _pumpEdit(WidgetTester tester, _EditAdapter adapter) async {
  final client = DioClient(
    storage: SecureStorageService(),
    baseUrl: 'http://127.0.0.1',
  );
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        tailoringCreateRepositoryProvider.overrideWithValue(
          TailoringCreateRepository(client: client),
        ),
      ],
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: CreateInvoiceScreen(
            mode: TailoringInvoiceMode.edit,
            billKey: const CuttingBillKey(billNo: 22207, year: 2026),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _expectRemovedEditFieldsAbsent() {
  for (final label in const [
    'عنوان الفاتورة',
    'خصم السطر',
    'نسبة الخصم',
    'قيمة الخصم',
    'حساب الطرف',
    'عملة الفاتورة',
    'سعر الصرف',
    'عملة الحساب',
    'سعر صرف الحساب',
    'أساس الاحتساب',
    'الحوالة عبر',
    'الإجمالي النهائي',
  ]) {
    expect(
      find.text(label),
      findsNothing,
      reason: '$label must not exist in edit mode',
    );
  }
}

void _expectPayloadWithoutRemovedFields(Map<String, dynamic> payload) {
  final customer = Map<String, dynamic>.from(payload['customer'] as Map);
  final finance = Map<String, dynamic>.from(payload['finance'] as Map);
  expect(customer, isNot(contains('address')));
  expect(payload, isNot(contains('sales_detail_discount')));
  for (final key in const [
    'acc_no',
    'discount',
    'discount_rate',
    'line_discount',
    'cur_no',
    'cur_price',
    'cur_no1',
    'cur_price1',
    'select1',
    'transfer_through',
    'total',
  ]) {
    expect(
      finance,
      isNot(contains(key)),
      reason: '$key must not be sent by edit mode',
    );
  }
}

void main() {
  testWidgets(
    'the shared edit form locks content and keeps only allowed money fields editable',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final adapter = _EditAdapter([_reference(), _snapshot()]);
      await _pumpEdit(tester, adapter);

      expect(find.text('تعديل فاتورة تفصيل'), findsOneWidget);
      expect(find.text('يدوي 15463'), findsOneWidget);
      expect(find.text('طلب 262115463'), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text('يدوي 15463'),
          matching: find.byType(AppBar),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(
          of: find.text('طلب 262115463'),
          matching: find.byType(AppBar),
        ),
        findsOneWidget,
      );
      expect(
        find.textContaining('المحتوى مقفل بعد «تسليم للقص»'),
        findsOneWidget,
      );
      expect(find.text('الرقم اليدوي'), findsNothing);
      expect(find.text('رقم الطلب (OHID)'), findsNothing);
      expect(find.text('التاريخ'), findsOneWidget);
      expect(find.text('2026-11-01'), findsOneWidget);
      expect(find.text('الفئة'), findsOneWidget);
      expect(find.text('1-عادية'), findsOneWidget);
      expect(find.text('الإجمالي النهائي'), findsNothing);
      expect(_fieldWithText('850'), findsNothing);
      expect(_fieldWithText('1000'), findsOneWidget);
      _expectRemovedEditFieldsAbsent();

      final addFabric = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'إضافة قماش'),
      );
      expect(addFabric.onPressed, isNull);

      await tester.enterText(_fieldWithText('1000'), '900');
      await tester.pump();

      expect(
        adapter.captured.where((request) => request.method != 'GET'),
        isEmpty,
      );
    },
  );

  testWidgets('financial save omits every removed edit field', (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final adapter = _EditAdapter([_reference(), _snapshot(), _snapshot()]);
    await _pumpEdit(tester, adapter);
    await tester.enterText(_fieldWithText('1000'), '900');
    await tester.pump();
    await tester.tap(find.text('حفظ التعديلات المالية والآمنة'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(adapter.writeBodies, hasLength(1));
    final payload = adapter.writeBodies.single;
    _expectPayloadWithoutRemovedFields(payload);
    expect((payload['piece_prices'] as List).single['price'], 900);
  });

  testWidgets('full save keeps identity but omits every removed edit field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final snapshot = _snapshot();
    final data = Map<String, dynamic>.from(snapshot['data'] as Map);
    final model = Map<String, dynamic>.from(
      (data['models'] as List).first as Map,
    );
    model['specs'] = {
      ...Map<String, dynamic>.from(model['specs'] as Map),
      'com_cabak_type': 'قماش',
      'neck_type': 'قطري',
      'pocket_or_without': 'جيوب',
      'gabzor_type': 'قالب',
      'mobile_pocket': 'عادي',
    };
    data['models'] = [model];
    data['capability'] = {
      'mode': 'full',
      'cutting_handover_reached': false,
      'financial_editable': true,
      'reasons': [],
      'locked_groups': [],
    };
    final adapter = _EditAdapter([
      _reference(),
      {'success': true, 'data': data},
      {'success': true, 'data': data},
    ]);
    await _pumpEdit(tester, adapter);
    await tester.enterText(_fieldWithText('1000'), '900');
    await tester.pump();
    await tester.tap(find.text('حفظ التعديلات'));
    await tester.pumpAndSettle();
    expect(find.text('ملخص التعديل قبل الحفظ'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'حفظ'));
    await tester.pumpAndSettle();

    expect(adapter.writeBodies, hasLength(1));
    final payload = adapter.writeBodies.single;
    _expectPayloadWithoutRemovedFields(payload);
    expect((payload['header'] as Map)['manual_bill_no'], 15463);
    expect((payload['header'] as Map)['date'], '2026-11-01');
    final models = payload['models'] as List;
    final pieces = (models.single as Map)['pieces'] as List;
    expect((pieces.single as Map)['price'], 900);
  });

  testWidgets(
    'a legacy invoice without pieces keeps its stored total without a total field',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final snapshot = _snapshot();
      final data = Map<String, dynamic>.from(snapshot['data'] as Map);
      data['models'] = [];
      data['finance'] = {
        ...Map<String, dynamic>.from(data['finance'] as Map),
        'gross': '0',
        'line_discount': '0',
        'discount': '0',
        'discount_rate': '0',
        'total': '500',
        'net': '300',
        'remaining': '300',
      };
      data['capability'] = {
        'mode': 'full',
        'cutting_handover_reached': false,
        'financial_editable': true,
        'reasons': [],
        'locked_groups': [],
      };
      final adapter = _EditAdapter([
        _reference(),
        {'success': true, 'data': data},
      ]);
      await _pumpEdit(tester, adapter);

      expect(find.text('تعديل كامل — قبل «تسليم للقص»'), findsNWidgets(2));
      expect(find.text('الإجمالي النهائي'), findsNothing);
      expect(_fieldWithText('500'), findsNothing);
      expect(find.text('500'), findsOneWidget);
      await tester.tap(find.text('تعديل مالي فقط'));
      await tester.pump();
      expect(find.text('العودة للتعديل الكامل'), findsOneWidget);
      await tester.enterText(_fieldWithText('200'), '250');
      await tester.pump();
      expect(_fieldWithText('250'), findsOneWidget);
      expect(
        adapter.captured.where((request) => request.method != 'GET'),
        isEmpty,
      );
    },
  );
}
