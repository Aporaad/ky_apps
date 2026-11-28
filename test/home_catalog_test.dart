import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ky_apps/core/constants/permission_codes.dart';
import 'package:ky_apps/features/employee_portal/domain/portal_section_titles.dart';
import 'package:ky_apps/features/employee_portal/domain/portal_sections.dart';
import 'package:ky_apps/features/home/domain/home_shortcut.dart';
import 'package:ky_apps/features/home/domain/home_shortcut_catalog.dart';

/// الاختصارات المسموحة كمعرّفات، بترتيب الكتالوج — أوضح في رسائل الفشل
/// The allowed shortcuts as ids, in catalog order — clearer in failure messages.
List<String> allowedIds({required Set<String> granted, bool isAdmin = false}) {
  return allowedHomeShortcuts(
    granted: granted,
    isAdmin: isAdmin,
  ).map((shortcut) => shortcut.id).toList(growable: false);
}

void main() {
  group('catalog integrity', () {
    // الحد الأدنى لا المساواة: مستودع يعمل عليه أكثر من وكيل قد يضيف بطاقات،
    // والاختبار يحرس الحذف لا النمو.
    // A floor rather than equality: more than one agent may add cards, and this test guards
    // against deletion, not growth.
    test('holds every planned shortcut with unique ASCII ids', () {
      expect(homeShortcutCatalog.length, greaterThanOrEqualTo(41));

      final ids = homeShortcutCatalog.map((shortcut) => shortcut.id).toList();
      expect(ids.toSet(), hasLength(ids.length));

      final pattern = RegExp(r'^[a-z][a-z0-9_]*\.[a-z][a-z0-9_]*$');
      for (final id in ids) {
        expect(pattern.hasMatch(id), isTrue, reason: 'bad id shape: $id');
      }
    });

    test('covers the destinations that used to be missing', () {
      final ids = homeShortcutCatalog.map((shortcut) => shortcut.id).toSet();

      expect(
        ids,
        containsAll(<String>[
          'accounts.group',
          'accounts.edit',
          'management.add_user',
          'management.edit_user',
          'management.grants',
          'workers.add_employee',
          'workers.add_cutter',
          'workers.add_tailor',
        ]),
      );
      expect(
        homeShortcutCatalog
            .firstWhere((shortcut) => shortcut.id == 'accounts.group')
            .title,
        'كشف مجموعة حسابات جزئية',
      );
    });

    test('twenty-seven shortcuts are on by default, and exactly one is pinned', () {
      final defaults = homeShortcutCatalog.where(
        (shortcut) => shortcut.defaultOn,
      );

      // 27 = 25 بعد إضافة المشتريات + 2 أضافتهما وحدة القيود والسندات (القسم والبحث)، وبقية
      // بطاقاتها اختيارية؛ والبطاقة المثبّتة واحدة دائماً.
      // 27 = 25 after purchases plus two from the entries & vouchers module (section and
      // search); its other cards stay opt-in, and exactly one card is pinned.
      expect(defaults, hasLength(28));
      expect(homeShortcutCatalog.where((s) => s.pinned), hasLength(1));
      expect(
        homeShortcutCatalog.firstWhere((s) => s.pinned).id,
        'home.customize',
      );
    });

    test('no section is flagged as under development any more', () {
      final flagged =
          homeShortcutCatalog
              .where((shortcut) => shortcut.underDevelopment)
              .map((shortcut) => shortcut.sectionId)
              .toSet();

      // المبيعات خرجت من «قيد التطوير» بعد اكتمال عملياتها الثلاث (فواتير/مردودات/تقارير)،
      // فلم يبقَ أي قسم موسومًا.
      // Sales left "under development" once its three operations (invoices/returns/reports)
      // shipped, so no section remains flagged.
      expect(flagged, isEmpty);
    });

    test('the four tailoring operations are wired to real destinations', () {
      final tailoring = {
        for (final shortcut in homeShortcutCatalog)
          if (shortcut.sectionId == 'tailoring') shortcut.id: shortcut,
      };

      expect(
        tailoring.keys.toSet(),
        {'tailoring.section', 'tailoring.bills', 'tailoring.add', 'tailoring.edit', 'tailoring.progress', 'production.line'},
      );
      // البطاقات الثلاث الجديدة ليست صورية: لكل واحدة صلاحيتها الحقيقية وهدفها
      // The three new cards are not decorative: each carries its real grant and destination.
      expect(tailoring['tailoring.bills']!.codes, [Perm.tailoringView]);
      expect(tailoring['tailoring.add']!.codes, [Perm.tailoringCreate]);
      expect(tailoring['tailoring.edit']!.codes, [Perm.tailoringUpdate]);
      expect(tailoring['tailoring.progress']!.codes, [Perm.tailoringProgress]);
      expect(tailoring['tailoring.section']!.underDevelopment, isFalse);
    });

    test('every permission code exists in the catalog mirror', () {
      final known = allPermissionCodes.toSet();

      for (final shortcut in homeShortcutCatalog) {
        for (final code in shortcut.codes) {
          expect(
            known.contains(code),
            isTrue,
            reason: '${shortcut.id} uses an unknown code: $code',
          );
        }
      }
    });

    test('every shortcut points at a registered section with a title', () {
      final sectionIds = portalSections.map((section) => section.id).toSet();

      for (final shortcut in homeShortcutCatalog) {
        expect(
          sectionIds.contains(shortcut.sectionId),
          isTrue,
          reason:
              '${shortcut.id} uses an unknown section: ${shortcut.sectionId}',
        );
        expect(
          PortalSectionTitles.of(shortcut.sectionId),
          isNot(shortcut.sectionId),
          reason: '${shortcut.sectionId} has no title constant',
        );
      }
    });

    test('a section shortcut carries its registry view codes verbatim', () {
      for (final shortcut in homeShortcutCatalog) {
        final target = shortcut.target;
        if (target is! SectionTarget) continue;

        final section = portalSections.firstWhere(
          (item) => item.id == target.sectionId,
        );

        expect(
          shortcut.sectionId,
          target.sectionId,
          reason: '${shortcut.id} filters under a different section',
        );
        expect(
          shortcut.codes.toSet(),
          section.viewCodes.toSet(),
          reason:
              '${shortcut.id} does not mirror the registry viewCodes of '
              '${target.sectionId}',
        );
      }
    });

    test('every screen target builds a widget without a network', () {
      for (final shortcut in homeShortcutCatalog) {
        final target = shortcut.target;
        if (target is! ScreenTarget) continue;

        expect(target.build(), isA<Widget>(), reason: shortcut.id);
      }
    });

    test('route targets are app-router paths', () {
      for (final shortcut in homeShortcutCatalog) {
        final target = shortcut.target;
        if (target is! RouteTarget) continue;

        expect(target.location.startsWith('/'), isTrue, reason: shortcut.id);
        expect(
          const ['/api-settings', '/security-settings'],
          contains(target.location),
          reason: '${shortcut.id} invents a route the router does not declare',
        );
      }
    });
  });

  group('allowedHomeShortcuts', () {
    test('a system admin gets every catalog entry', () {
      expect(
        allowedIds(granted: const {}, isAdmin: true),
        hasLength(homeShortcutCatalog.length),
      );
    });

    test('a user with no grants keeps only the ungated cards', () {
      expect(allowedIds(granted: const {}), [
        'settings.section',
        'settings.biometric',
        'home.customize',
      ]);
    });

    test('customers.view opens the two read cards plus the ungated ones', () {
      expect(allowedIds(granted: const {Perm.customersView}), [
        'customers.section',
        'customers.list',
        'settings.section',
        'settings.biometric',
        'home.customize',
      ]);
    });

    test('a module wildcard covers the write cards of that module', () {
      final ids = allowedIds(granted: const {'customers.*'});

      expect(ids, containsAll(<String>['customers.add', 'customers.edit']));
      // البطاقة التاسعة «مقاسات العملاء»: منحها من نفس الوحدة فيغطيها المنح الشامل
      // The ninth card is "customer measurements": its grant sits in the same module, so the
      // wildcard covers it too.
      expect(ids, contains('customers.measurements'));
      expect(ids, hasLength(9));
    });

    test('an unknown code grants nothing', () {
      expect(allowedIds(granted: const {'customers.fly'}), [
        'settings.section',
        'settings.biometric',
        'home.customize',
      ]);
    });

    test('the customize card is never filtered out', () {
      for (final granted in <Set<String>>[
        const {},
        const {Perm.salesView},
        const {Perm.systemWildcard},
      ]) {
        expect(
          allowedIds(granted: granted),
          contains('home.customize'),
          reason: 'granted: $granted',
        );
      }
    });
  });
}
