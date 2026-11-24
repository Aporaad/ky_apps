import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/services/data/models/message_filter.dart';
import 'package:ky_apps/features/services/data/models/message_model.dart';
import 'package:ky_apps/features/services/presentation/widgets/message_card.dart';
import 'package:ky_apps/features/services/presentation/widgets/message_filter_sheet.dart';

/// تجاوزات المساحة في واجهات الرسائل — تُقاس على أضيق هاتف قبل أي مراجعة بصرية
/// Message-screen overflows — measured on the narrowest phone before any visual review.
///
/// الشكويان الحيّتان كانتا: بطاقة رسالة بستّ أيقونات، وشريط تحديد متعدد آخره زر إغلاق — كلاهما كان
/// صفاً واحداً يتجاوز العرض. هنا نُثبّت أن البطاقة والنافذة تُرسمان بلا استثناء على 360×640.
/// The two live complaints were a card with six icons and a selection bar ending in a close button,
/// both single rows that overflowed. This pins the card and the sheet at 360×640.
MessageModel _message({int actions = 6}) {
  final all = [
    MessageAction.view,
    MessageAction.edit,
    MessageAction.pause,
    MessageAction.sendNow,
    MessageAction.resend,
    MessageAction.delete,
  ];

  return MessageModel(
    id: 11478,
    source: 'queue',
    status: MessageStatus.pending,
    isSent: 'F',
    mobileNo: '967776326329',
    customerName: 'عبدالرحمن محمد العمري',
    messageText:
        'الاخ عبدالرحمن محمد العمري، تهنئتكم مؤسسة الكبودي للخياطة الرجالية اطيب التحايا، ونود افادتكم',
    attempts: 5,
    attemptLimit: 5,
    createdAt: '2026-11-24 23:40:56',
    updatedAt: '2026-11-24 23:41:10',
    actions: all.take(actions).toList(),
  );
}

void main() {
  testWidgets('the message card fits a 360-wide phone with six actions', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MessageCard(
              message: _message(),
              onAction: (_) {},
              onLongPress: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('the same card fits while a message is selected', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: MessageCard(
              message: _message(),
              selectionMode: true,
              selected: true,
              onAction: (_) {},
              onLongPress: () {},
              onToggleSelection: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  for (final whatsapp in [true, false]) {
    testWidgets('the filter sheet fits a 360-wide phone (whatsapp=$whatsapp)', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MessageFilterSheet(
              initial: const MessageFilter(),
              isWhatsapp: whatsapp,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);

      // زر التطبيق موجود ومقاسه ثابتة — لا نلمسه لأنه يغلق الطريق الوحيد في هذا الهيكل الاختباري
      // The apply button exists and is laid out; it is not tapped because it would pop the only route.
      expect(find.text('تطبيق'), findsOneWidget);
      expect(tester.getSize(find.text('تطبيق')).height, lessThan(40));
    });
  }
}
