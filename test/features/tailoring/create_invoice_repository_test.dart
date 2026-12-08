import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/tailoring/data/models/tailoring_create_models.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';

/// مستودع الإنشاء على عميل Dio وهمي — المسارات والمعاملات وأخطاء الرفض
/// The creation repository over a fake Dio client — the paths, parameters and refusal errors.
///
/// المحمي هنا: مسارات `create/*` المستقلة، وتحميل 409 ببيانات العميل الموجود، ورسائل
/// 422 من الخادم تصل كما هي للواجهة.
/// Guarded here: the separate `create/*` paths, the 409 carrying the existing customer, and
/// the 422 messages reaching the UI verbatim.
class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter(this.bodies, {this.statuses = const {}});

  /// الردود بالترتيب — أو رد واحد يتكرر / the responses in order, or one repeated response.
  final List<Object> bodies;
  final Map<int, int> statuses;

  final List<RequestOptions> captured = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    captured.add(options);
    final index = captured.length - 1;
    final body = index < bodies.length ? bodies[index] : bodies.last;
    final status = statuses[index] ?? 200;
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

TailoringCreateRepository _repo(_CapturingAdapter adapter) {
  final client = DioClient(
    storage: SecureStorageService(),
    baseUrl: 'http://127.0.0.1',
  );
  // بلا معترضات كي لا يلمس التخزين الآمن في الاختبار / no interceptors, no secure storage.
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;
  return TailoringCreateRepository(client: client);
}

Map<String, dynamic> _referenceBody() => {
  'success': true,
  'message': 'ok',
  'data': {
    'next': {
      'bill_no': '22202',
      'manual_bill_no': '15463',
      'year': '2026',
      'ohid_preview': '262115463',
    },
    'model_families': [
      {'value': '1', 'label': 'قطري', 'type_no': '301'},
    ],
    'specs': {
      'button_type': [
        {'value': 'طقطق', 'group': '11'},
      ],
    },
    'default_measurements': [],
    'accounts': {'credit': [], 'cash': []},
    'limits': {'max_models': '20', 'max_pieces': '200'},
  },
};

Map<String, dynamic> _saveBody() => {
  'success': true,
  'message': 'تم',
  'data': {
    'bill_no': '22202',
    'year': '2026',
    'manual_bill_no': '15463',
    'ohid': '262115463',
    'entry_no': '5260007860',
    'total': '11000',
    'paid': '0',
    'remaining': '11000',
    'pieces_count': '1',
    'customer_created': '0',
  },
};

Map<String, dynamic> _validPayload() => {
  'customer': {'mode': 'existing', 'cust_no': 1784},
  'header': {'bill_kind': 1},
  'models': [
    {
      'shape_style_no': 2,
      'measurements': {'l1': 38, 'l5': 14},
      'specs': {'button_type': 'طقطق'},
      'pieces': [
        {
          'sanf_no': 1986,
          'sanf_dno': 10101051801,
          'cloth_type': 'عرضين',
          'price': 11000,
          'from_store': 1,
        },
      ],
    },
  ],
  'finance': {'paid': 0, 'cust_known': true, 'credit_account': 41210001},
};

void main() {
  group('TailoringCreateRepository reads', () {
    test(
      'fetchReference hits the create/reference route and parses the payload',
      () async {
        final adapter = _CapturingAdapter([_referenceBody()]);
        final repo = _repo(adapter);

        final ref = await repo.fetchReference();

        expect(adapter.captured.single.path, '/tailoring/create/reference');
        expect(ref.next?.manualBillNo, 15463);
        expect(ref.families.single.label2, 'قطري');
      },
    );

    test('searchCustomers sends the search and the limit', () async {
      final adapter = _CapturingAdapter([
        {
          'success': true,
          'data': [
            {
              'CUST_NO': '1784',
              'CUST_NAME': 'خالد سالم',
              'TEL1': '776023621',
              'ACC_NO': '12311783',
              'STOPPING_CUST': '0',
            },
          ],
        },
      ]);
      final repo = _repo(adapter);

      final customers = await repo.searchCustomers('خالد', limit: 15);

      expect(adapter.captured.single.path, '/tailoring/create/customers');
      expect(adapter.captured.single.queryParameters['search'], 'خالد');
      expect(adapter.captured.single.queryParameters['limit'], 15);
      expect(customers.single.custNo, 1784);
      expect(customers.single.label, 'خالد سالم');
      expect(customers.single.accNo, 12311783);
    });

    test('fetchPreviousModels hits the per-customer route', () async {
      final adapter = _CapturingAdapter([
        {
          'success': true,
          'data': [
            {
              'bill_no': '22096',
              'year': '2026',
              'seq_no': '85965',
              'shape_style_no': '2',
              'type_name': 'حجازي',
              'beneficiary': 'أحمد',
              'manual_bill_no': '15379',
              'date': '2026-11-19',
              'pieces_count': '1',
            },
          ],
        },
      ]);
      final repo = _repo(adapter);

      final models = await repo.fetchPreviousModels(1784);

      expect(
        adapter.captured.single.path,
        '/tailoring/create/customers/1784/previous-models',
      );
      expect(models.single.billNo, 22096);
      expect(models.single.piecesCount, 1);
    });

    test('fetchPreviousModelsPage rejects HTML/non-JSON responses clearly', () async {
      final adapter = _CapturingAdapter(['<html>hotspot login</html>']);
      final repo = _repo(adapter);

      expect(
        () => repo.fetchPreviousModelsPage(1784),
        throwsA(
          isA<TailoringCreateException>().having(
            (e) => e.message,
            'message',
            contains('تعذّر الاتصال بخادم المقاسات'),
          ),
        ),
      );
    });

    test('fetchPreviousModelsPage sends pagination and reads has_more', () async {
      final adapter = _CapturingAdapter([
        {
          'success': true,
          'data': [],
          'meta': {
            'page': 2,
            'limit': 30,
            'scope': 'all',
            'has_more': true,
          },
        },
      ]);
      final repo = _repo(adapter);

      final result = await repo.fetchPreviousModelsPage(
        1784,
        all: true,
        search: 'حربي',
        page: 2,
        limit: 30,
      );

      expect(adapter.captured.single.queryParameters['scope'], 'all');
      expect(adapter.captured.single.queryParameters['search'], 'حربي');
      expect(adapter.captured.single.queryParameters['page'], 2);
      expect(adapter.captured.single.queryParameters['limit'], 30);
      expect(result.page, 2);
      expect(result.hasMore, isTrue);
    });

    test(
      'fetchFabricVariants hits the fabric-variant route with the width',
      () async {
        final adapter = _CapturingAdapter([
          {
            'success': true,
            'data': [
              {
                'SANF_DNO': '10101051801',
                'SANF_DNAME': 'العمران مقلم ملون ع58',
                'COLOR_NO': '1',
                'AVAILABLE': '66.9',
                'CLOTH_TYPE': 'عرضين',
              },
            ],
          },
        ]);
        final repo = _repo(adapter);

        final variants = await repo.fetchFabricVariants(1986);

        expect(
          adapter.captured.single.path,
          '/tailoring/create/fabrics/1986/variants',
        );
        expect(variants.single.sanfDno, 10101051801);
        expect(variants.single.available, 66.9);
        expect(variants.single.clothType, 'عرضين');
      },
    );

    test(
      'fetchBeneficiaries sends scope=all for the system-wide load',
      () async {
        final adapter = _CapturingAdapter([
          {
            'success': true,
            'data': ['أحمد', 'سالم'],
          },
        ]);
        final repo = _repo(adapter);

        final names = await repo.fetchBeneficiaries(1784, all: true);

        expect(
          adapter.captured.single.path,
          '/tailoring/create/customers/1784/beneficiaries',
        );
        expect(adapter.captured.single.queryParameters['scope'], 'all');
        expect(names, ['أحمد', 'سالم']);
      },
    );
  });

  group('TailoringCreateRepository writes', () {
    test(
      'quotePiece posts to the quote route and parses the numbers',
      () async {
        final adapter = _CapturingAdapter([
          {
            'success': true,
            'data': {
              'hinsh': '70',
              'yards': '1.94',
              'available': '66.9',
              'enough': '1',
              'stk_cost': '1000',
              'estimated_cost': '3800',
              'sanf_cost': '8500',
              'default_price': '11000',
              'pricing_status': 'calculated',
            },
          },
        ]);
        final repo = _repo(adapter);

        final quote = await repo.quotePiece({
          'shape_style_no': 2,
          'l1': 38,
          'l5': 14,
          'cloth_type': 'عرضين',
          'sanf_no': 1986,
          'sanf_dno': 10101051801,
          'from_store': 1,
          'qty': 1,
        });

        expect(adapter.captured.single.path, '/tailoring/create/quote');
        expect(quote.hinsh, 70);
        expect(quote.yards, 1.94);
        expect(quote.defaultPrice, 11000);
      },
    );

    test(
      'saveBill posts the payload to the bills route and parses the result',
      () async {
        final adapter = _CapturingAdapter([_saveBody()]);
        final repo = _repo(adapter);

        final payload = _validPayload();
        final result = await repo.saveBill(payload);

        expect(adapter.captured.single.path, '/tailoring/create/bills');
        expect(adapter.captured.single.method, 'POST');
        expect(adapter.captured.single.data, payload);

        // نموذج القماش لا يُستبدل برقم الموديل — كلاهما يُرسل في موضعه الصحيح
        // The fabric identifiers stay separate from the model item resolved on the server.
        final model =
            (payload['models'] as List).single as Map<String, dynamic>;
        final specs = model['specs'] as Map<String, dynamic>;
        final piece = (model['pieces'] as List).single as Map<String, dynamic>;
        expect(piece['sanf_no'], 1986);
        expect(piece['sanf_dno'], 10101051801);
        expect(specs, isNot(contains('buttons_num')));

        expect(result.billNo, 22202);
        expect(result.entryNo, 5260007860);
        expect(result.remaining, 11000);
      },
    );

    test(
      'a 409 duplicate-name response carries the existing customer',
      () async {
        final adapter = _CapturingAdapter(
          [
            {
              'success': false,
              'message': 'يوجد عميل بهذا الاسم — اختر استخدام العميل الموجود',
              'errors': {'customer.name': 'duplicate name'},
              'data': {
                'existing_customer': {
                  'CUST_NO': '1784',
                  'CUST_NAME': 'خالد سالم',
                },
              },
            },
          ],
          statuses: {0: 409},
        );
        final repo = _repo(adapter);

        try {
          await repo.saveBill(_validPayload());
          fail('expected TailoringCreateException');
        } on TailoringCreateException catch (e) {
          expect(e.statusCode, 409);
          expect(e.message, contains('يوجد عميل بهذا الاسم'));
          final existing = e.errors['data']?['existing_customer'];
          expect(existing, isNotNull);
          expect(
            TailoringCustomerOption.fromJson(
              Map<String, dynamic>.from(existing as Map),
            ).custNo,
            1784,
          );
        }
      },
    );

    test('a 422 refusal surfaces the server message verbatim', () async {
      final adapter = _CapturingAdapter(
        [
          {
            'success': false,
            'message': 'الكمية المتوفرة أقل من المطلوب',
            'errors': {'pieces.0.sanf_dno': 'insufficient'},
          },
        ],
        statuses: {0: 422},
      );
      final repo = _repo(adapter);

      try {
        await repo.saveBill(_validPayload());
        fail('expected TailoringCreateException');
      } on TailoringCreateException catch (e) {
        expect(e.statusCode, 422);
        expect(e.message, 'الكمية المتوفرة أقل من المطلوب');
        expect(e.errors['pieces.0.sanf_dno'], 'insufficient');
      }
    });

    test('a success:false body with HTTP 200 still refuses', () async {
      final adapter = _CapturingAdapter([
        {'success': false, 'message': 'تعارض في الترقيم — أعد المحاولة'},
      ]);
      final repo = _repo(adapter);

      expect(
        () => repo.saveBill(_validPayload()),
        throwsA(isA<TailoringCreateException>()),
      );
    });
  });
}
