import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/features/home/domain/home_card_size.dart';
import 'package:ky_apps/features/home/domain/home_shortcut_catalog.dart';
import 'package:ky_apps/features/home/presentation/widgets/home_shortcut_grid.dart';

Future<void> _loadCairo() async {
  for (final weight in <String>['Regular', 'Bold']) {
    final file = File('assets/fonts/Cairo-$weight.ttf');
    if (!file.existsSync()) continue;
    final bytes = await file.readAsBytes();
    final loader = FontLoader('Cairo')
      ..addFont(Future<ByteData>.value(ByteData.view(bytes.buffer)));
    await loader.load();
  }
}

void main() {
  setUpAll(_loadCairo);

  for (final size in HomeCardSize.values) {
    for (final scale in <double>[1.0, 1.15, 1.25]) {
      testWidgets('sweep ${size.name} scale=$scale', (tester) async {
        final failures = <String>[];
        for (var width = 280.0; width <= 520; width += 1) {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(
                fontFamily: 'Cairo',
                useMaterial3: true,
              ),
              builder:
                  (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
              home: Scaffold(
                body: SingleChildScrollView(
                  child: HomeShortcutGrid(
                    shortcuts: homeShortcutCatalog.take(10).toList(),
                    size: size,
                    columns: 0,
                    onOpen: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          final error = tester.takeException();
          if (error != null) {
            failures.add('w=$width -> $error');
          }
        }
        // ignore: avoid_print
        if (failures.isNotEmpty) print('SWEEP ${size.name} scale=$scale: $failures');
      });
    }
  }
}
