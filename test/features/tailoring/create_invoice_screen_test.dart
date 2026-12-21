import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/network/dio_client.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/core/storage/secure_storage_service.dart';
import 'package:ky_apps/features/auth/presentation/providers/auth_notifier.dart';
import 'package:ky_apps/features/tailoring/data/repositories/tailoring_create_repository.dart';
import 'package:ky_apps/features/tailoring/presentation/providers/tailoring_create_providers.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/create_invoice_screen.dart';
import 'package:ky_apps/features/tailoring/presentation/screens/multi_invoice_host_screen.dart';

/// شاشة إنشاء فاتورة التفصيل — الحالات الأربع ووقف الحفظ قبل اكتمال البيانات
/// The creation screen — the four states and the save blocking on incomplete data.
///
/// ── حفظ ناقص لا يصدر أي طلب: التحقق المحلي يرفض بـ SnackBar قبل الوصول للشبكة، وهذه
///    حماية المُدخل من فقدان بياناته (قاعدة الخطة §6/6).
/// ── An incomplete save issues no request: the local validation refuses with a SnackBar
///    before any network round-trip, protecting the clerk's inputs (plan §6/6).
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(
    this.bodies, {
    this.failFirst = false,
    this.pathBodies,
  });

  final List<Object> bodies;

  /// الرفض عند أول طلب — لمحاكاة فشل المرجع / failing the first call — a failed reference.
  final bool failFirst;

  final Map<String, List<Object>>? pathBodies;

  final List<RequestOptions> captured = [];
  final Map<String, int> _pathIndexes = {};

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    captured.add(options);
    final index = captured.length - 1;

    if (failFirst && index == 0) {
      return ResponseBody.fromString(
        jsonEncode({'success': false, 'message': 'تعذّر جلب مرجع الإنشاء'}),
        500,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    final path = options.uri.path;
    final scripted = pathBodies?[path];
    final Object body;
    if (scripted != null) {
      final pathIndex = _pathIndexes[path] ?? 0;
      _pathIndexes[path] = pathIndex + 1;
      body = scripted[pathIndex < scripted.length ? pathIndex : scripted.length - 1];
    } else {
      body = index < bodies.length ? bodies[index] : bodies.last;
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Widget _host(ProviderScope scope) => MaterialApp(
  home: Directionality(textDirection: TextDirection.rtl, child: scope),
);

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this.canMarkKnownCustomer);

  final bool canMarkKnownCustomer;

  @override
  AuthState build() => AuthState(
    permissions: canMarkKnownCustomer ? {Perm.tailoringKnownCustomer} : const {},
  );
}

ProviderScope _scope(
  HttpClientAdapter adapter, {
  bool canMarkKnownCustomer = false,
}) {
  final client = DioClient(
    storage: SecureStorageService(),
    baseUrl: 'http://127.0.0.1',
  );
  client.dio.interceptors.clear();
  client.dio.httpClientAdapter = adapter;

  return ProviderScope(
    overrides: [
      authNotifierProvider.overrideWith(
        () => _TestAuthNotifier(canMarkKnownCustomer),
      ),
      tailoringCreateRepositoryProvider.overrideWithValue(
        TailoringCreateRepository(client: client),
      ),
    ],
    child: const CreateInvoiceScreen(),
  );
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
    'bill_kinds': [
      {'value': '1', 'label': 'عادية'},
    ],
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

Map<String, dynamic> _numbersBody() => {
  'success': true,
  'data': {
    'bill_no': '22202',
    'manual_bill_no': '15463',
    'year': '2026',
    'ohid_preview': '262115463',
  },
};

void main() {
  testWidgets('a failed reference shows the error state with a retry', (
    tester,
  ) async {
    final adapter = _ScriptedAdapter([_referenceBody()], failFirst: true);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    // شاشة الخطأ: الرسالة وزر إعادة المحاولة / the error screen: message and retry.
    expect(find.text('تعذّر جلب مرجع الإنشاء'), findsOneWidget);
    expect(find.text('إعادة المحاولة'), findsOneWidget);

    // إعادة المحاولة تصير للمرجع الثاني فتفتح النموذج / the retry hits the second call.
    await tester.tap(find.text('إعادة المحاولة'));
    await tester.pumpAndSettle();

    expect(find.text('بيانات الطلب'), findsOneWidget);
  });

  testWidgets('the loaded form shows estimated numbers and a creation kind picker', (
    tester,
  ) async {
    final adapter = _ScriptedAdapter([_referenceBody(), _numbersBody()]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    // معاينة الأرقام التقديرية في الترويسة / the estimated-numbers preview in the bar.
    expect(find.textContaining('فاتورة 22202'), findsOneWidget);
    expect(find.textContaining('دفتر 15463'), findsOneWidget);

    // الفئة قابلة للاختيار من الشريط، والملغية لا تظهر في الإنشاء.
    // The top-bar kind picker is available; cancelled is hidden during creation.
    expect(find.byTooltip('فئة الفاتورة'), findsOneWidget);
    await tester.tap(find.byTooltip('فئة الفاتورة'));
    await tester.pumpAndSettle();
    expect(find.text('1 - عادية'), findsOneWidget);
    expect(find.text('2 - موقفة'), findsOneWidget);
    expect(find.text('4 - معلقة'), findsOneWidget);
    expect(find.textContaining('3 - ملغية'), findsNothing);
    await tester.tap(find.text('2 - موقفة'));
    await tester.pumpAndSettle();
    expect(find.text('2-موقفة'), findsOneWidget);
    expect(find.text('النوع: آجل'), findsOneWidget);

    // أقسام النموذج الأربعة حاضرة / the four form sections are present.
    expect(find.text('بيانات الطلب'), findsOneWidget);
    expect(find.text('الموديلات'), findsOneWidget);
    expect(find.text('المال'), findsOneWidget);
    expect(find.text('عميل معروف'), findsNothing);
  });

  testWidgets('known-customer option is visible and selectable with its grant', (
    tester,
  ) async {
    final adapter = _ScriptedAdapter([_referenceBody(), _numbersBody()]);

    await tester.pumpWidget(
      _host(_scope(adapter, canMarkKnownCustomer: true)),
    );
    await tester.pumpAndSettle();

    expect(find.text('عميل معروف'), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank_rounded), findsOneWidget);
    await tester.tap(find.text('عميل معروف'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_box_rounded), findsOneWidget);
  });

  testWidgets('host windows share one reference but fetch their own number estimates', (
    tester,
  ) async {
    final numbers = [
      {
        'success': true,
        'data': {
          'bill_no': '22202',
          'manual_bill_no': '15463',
          'year': '2026',
          'ohid_preview': '262115463',
        },
      },
      {
        'success': true,
        'data': {
          'bill_no': '22203',
          'manual_bill_no': '15464',
          'year': '2026',
          'ohid_preview': '262115464',
        },
      },
    ];
    final adapter = _ScriptedAdapter(
      const [],
      pathBodies: {
        '/tailoring/create/reference': [_referenceBody()],
        '/tailoring/create/next-numbers': numbers,
      },
    );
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
        child: const MaterialApp(home: MultiInvoiceHostScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('فاتورة 22202'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rail-add')));
    await tester.pumpAndSettle();
    expect(find.textContaining('فاتورة 22203'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rail-tab-w1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('فاتورة 22202'), findsOneWidget);

    expect(
      adapter.captured.where((r) => r.path.endsWith('/reference')).length,
      1,
    );
    expect(
      adapter.captured.where((r) => r.path.endsWith('/next-numbers')).length,
      2,
    );
  });

  testWidgets('saving an empty form is refused locally with no bills request', (
    tester,
  ) async {
    final adapter = _ScriptedAdapter([_referenceBody(), _numbersBody()]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pumpAndSettle();

    // رسالة التحقق المحلي / the local validation message.
    expect(find.text('اختر عميلاً أو أنشئ عميلاً جديداً'), findsOneWidget);

    // لا طلب كتابة وصل للخادم إطلاقاً / no write request ever reached the server.
    final writes =
        adapter.captured
            .where((r) => r.method == 'POST' && r.path.contains('/bills'))
            .length;
    expect(writes, 0);
  });

  testWidgets('an empty stopped bill reaches save confirmation without validation', (
    tester,
  ) async {
    final adapter = _ScriptedAdapter([_referenceBody(), _numbersBody()]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('فئة الفاتورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2 - موقفة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pumpAndSettle();

    expect(find.text('تأكيد حفظ الفاتورة'), findsOneWidget);
    expect(find.text('اختر عميلاً أو أنشئ عميلاً جديداً'), findsNothing);
    final writes = adapter.captured
        .where((r) => r.method == 'POST' && r.path.contains('/bills'))
        .length;
    expect(writes, 0);

    await tester.tap(find.text('مراجعة'));
    await tester.pumpAndSettle();
  });

  testWidgets('the model window adopts nothing when it is closed without saving', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final adapter = _ScriptedAdapter([
      _referenceBody(),
      _numbersBody(),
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
      {
        'success': true,
        'data': {
          'phones': ['776023621'],
        },
      },
    ]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    // لا موديل عند الفتح / no model on open.
    expect(find.textContaining('لا موديلات بعد'), findsOneWidget);

    await tester.tap(find.text('اختيار'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خالد سالم'));
    await tester.pumpAndSettle();

    // نافذة «موديل جديد» تُفتح تلقائياً بعد اختيار العميل (طلب المستخدم الحرفي) —
    // وإغلاقها بلا حفظ لا ينشئ موديلاً.
    // The new-model window opens automatically after picking the customer (literal
    // request) — and closing it without saving creates no model.
    expect(find.text('حفظ الموديل'), findsOneWidget);

    // الحفظ بلا مقاسات إلزامية ولا مواصفات مرفوض — النافذة تبقى مفتوحة
    // Saving without the mandatory measurements and specs is refused — the window stays.
    await tester.tap(find.text('حفظ الموديل'));
    await tester.pumpAndSettle();

    expect(find.text('حفظ الموديل'), findsOneWidget);
    expect(find.text('L1 مطلوب'), findsOneWidget);

    // الإشعار فوق النافذة يُزال بمؤقته — نُمرّر زمنه فلا يبقى مؤقت معلّق
    // The above-window notice removes itself on a timer — advance it so none is pending.
    await tester.pump(const Duration(seconds: 4));

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('حفظ الموديل'), findsNothing);
    expect(find.textContaining('لا موديلات بعد'), findsOneWidget);
  });

  testWidgets('the model window rises above the keyboard', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final adapter = _ScriptedAdapter([
      _referenceBody(),
      _numbersBody(),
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
      {
        'success': true,
        'data': {
          'phones': ['776023621'],
        },
      },
    ]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('اختيار'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خالد سالم'));
    await tester.pumpAndSettle();

    // النافذة فُتحت تلقائياً بعد اختيار العميل / the window auto-opened on pick.
    expect(find.text('حفظ الموديل'), findsOneWidget);

    // لوحة مفاتيح بارتفاع 300dp: نافذة الموديل كلها — وزر حفظها — تبقى فوقها
    // A 300dp keyboard: the whole model window — save button included — stays above it.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    final save = tester.getRect(find.text('حفظ الموديل'));
    expect(save.bottom, lessThanOrEqualTo(1600 - 300));

    final close = tester.getRect(find.byIcon(Icons.close_rounded));
    expect(close.top, greaterThanOrEqualTo(0));

    tester.view.resetViewInsets();
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
  });

  testWidgets('a bill without a piece is refused locally with no bills request', (
    tester,
  ) async {
    // شاشة كبيرة لترى كل النموذج دفعة واحدة / a large viewport to see the whole form.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final adapter = _ScriptedAdapter([
      _referenceBody(),
      _numbersBody(),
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
      // رقم واحد فقط ⇒ يُعتمد تلقائياً بلا نافذة اختيار أرقام
      // a single phone ⇒ adopted automatically, no phone-picker window.
      {
        'success': true,
        'data': {
          'phones': ['776023621'],
        },
      },
    ]);

    await tester.pumpWidget(_host(_scope(adapter)));
    await tester.pumpAndSettle();

    // اختيار العميل من النافذة الوسطية / picking the customer from the centred window.
    await tester.tap(find.text('اختيار'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('خالد سالم'));
    await tester.pumpAndSettle();

    // بطاقة العميل تعرض البيانات في نصوص منسقة داخل نفس السطر
    // The card shows the data as flowing rich text on the same line.
    expect(find.textContaining('خالد سالم'), findsOneWidget);
    expect(find.textContaining('رقم العميل: 1784'), findsOneWidget);

    // الهاتف في حقل قابل للتعديل — يُبحث عنه بنصه بين كل حقول الشاشة
    // The editable phone — found by its text among all the screen's fields.
    final phoneFields = tester
        .widgetList<TextField>(find.byType(TextField))
        .where((f) => f.controller?.text == '776023621');
    expect(phoneFields, hasLength(1));

    // نافذة الموديل فُتحت تلقائياً بعد اختيار العميل — تُغلق بلا حفظ كي يبقى بلا موديل
    // The model window auto-opened after the pick — closed without saving so the bill
    // stays model-less.
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    // بلا موديل: الحفظ يُرفض محلياً بأول رسالة تحقق ولا يصل أي طلب كتابة للخادم
    // Without a model: the save is refused locally with the first validation message and
    // no write request reaches the server.
    await tester.tap(find.text('حفظ الفاتورة'));
    await tester.pumpAndSettle();

    // لا موديل يُنشأ تلقائياً عند فتح الشاشة (طلب المستخدم الحرفي)
    // No model is created automatically when the screen opens (the user's literal request).
    expect(
      find.text('أضف موديلاً واحداً على الأقل من زر «موديل جديد»'),
      findsOneWidget,
    );
    expect(find.textContaining('لا موديلات بعد'), findsOneWidget);

    final writes =
        adapter.captured
            .where((r) => r.method == 'POST' && r.path.contains('/bills'))
            .length;
    expect(writes, 0);
  });
}
