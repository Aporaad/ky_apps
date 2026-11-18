# -*- coding: utf-8 -*-
"""Updates the counts and adds the finance section in both AGENTS guides (scratch doc tool)."""
import io

ROOT = 'AGENTS.md'
API = 'kyApp_API/AGENTS.md'


def patch(path, pairs):
    text = io.open(path, encoding='utf-8', newline='').read()
    for old, new in pairs:
        if old not in text:
            raise SystemExit('%s: missing %r' % (path, old[:60]))
        text = text.replace(old, new)
    io.open(path, 'w', encoding='utf-8', newline='').write(text)
    print('patched', path)


patch(ROOT, [
    (
        '| Sales, tailoring cards (كروت التفصيل), stores/inventory, home dashboard | **Placeholders** — '
        '`DataListScaffold`/`PortalSectionScaffold` empty states |',
        '| Sales, tailoring cards (كروت التفصيل), stores/inventory, purchases, home dashboard | **Working** — '
        'dashboards, lists, forms and official PDF/Excel for each (see §15) |\n'
        '| Entries & vouchers (القيود والسندات) | **Working** — dashboard, posted/temporary entries, '
        'receipts/payments (single & multi), financial search, wages report, PDF/Excel (see §15) |',
    ),
    ('147-code catalog (25 modules)', '240-code catalog (32 modules)'),
    ('← ALL Dart application code (244 files)', '← ALL Dart application code (454 files)'),
    ('the 147 IBAC codes + Arabic section titles', 'the 240 IBAC codes + Arabic section titles'),
    ('flutter_test (38 files, 354 tests)', 'flutter_test (92 files, 933 tests)'),
    ('# 138 registered API endpoints', '# 267 registered API endpoints'),
    ('for all 147 catalog codes', 'for all 240 catalog codes'),
    ('### Endpoint surface (138 API routes)', '### Endpoint surface (267 API routes)'),
    ('| **`auth:sanctum` + `permission:*`** | 126 | all business + admin routes |',
     '| **`auth:sanctum` + `permission:*`** | 255 | all business + admin routes |'),
    ('the catalog: 147 rows, 25 modules', 'the catalog: 240 rows, 32 modules'),
    ('### Flutter — `test/` (4 files, 51 tests, `flutter_test`)',
     '### Flutter — `test/` (92 files, 933 tests, `flutter_test`)'),
    ('Routes          138 in routes/api.php — 6 public, 6 auth-only, the rest auth:sanctum + permission:<code>',
     'Routes          267 in routes/api.php — 6 public, 6 auth-only, 255 auth:sanctum + permission:<code>'),
    ('Access          IBAC: APP_PERMISSIONS (147 codes / 25 modules)',
     'Access          IBAC: APP_PERMISSIONS (240 codes / 32 modules)'),
])

SECTION = u'''
## 15. Entries & vouchers module (2026-11-18)

`lib/features/finance/` is the sixth full business module, built from the plan in
`docs/Entries_and_Vouchers_Section_5c8d2544.md`.

| Layer | Where |
|---|---|
| Client | `lib/features/finance/` — dashboard, entry/voucher views (two templates), forms, list tools, PDF/Excel, search, wages |
| Server | `app/Http/Controllers/Finance/` (5 controllers, 30 routes) + `app/Support/Finance/` (4 classes) + `config/finance.php` |
| Permissions | 6 modules / 29 codes + 6 wildcards: `journal`, `journal_temp`, `receipts`, `payments`, `fin_search`, `wages` |
| Database | `ENTRY_MAIN`/`ENTRY_SUB`, `ENTRY_MAIN2`/`ENTRY_MAIN3`, `ENTRY_MAIN_PRIVILAGE`, `CASH_RECEIVE`, `CASH_SARF`, `BANK_RECEIVE`, `BANK_SARF` — no DDL, no migrations |
| Tests | `test/features/finance/` (6 files) · `kyApp_API/tests/Feature/FinanceTest.php` · `FinanceWriteSmokeTest.php` (gated by `FINANCE_WRITE_SMOKE=1`, writes to live Oracle — needs explicit approval) |

Rules that are easy to break:

- **One column contract.** `FinanceDocumentTable` feeds the screen, the PDF and Excel. The PDF
  builders reverse their cells because `pw.Table` and `pw.Row` ignore the page direction — without
  the reversal the first logical column lands at the far left.
- **Writes are manual-only.** Scalar types 1 (`journal`) and 100 (`closing`) are editable; a
  voucher's entry is edited through the voucher; every other type is view-only with its source badge.
- **Shared number series.** A temporary entry keeps its number when posted, so numbering reads the
  max across `ENTRY_MAIN` **and** `ENTRY_MAIN2`.
- **The forms must `watch` `financeMutationsProvider`.** It is `autoDispose`; reading it alone lets
  it dispose before the save completes, and the save returns with neither a result nor a message.
- **Exports reload every page** under the frozen query — never the visible cards.
'''

text = io.open(ROOT, encoding='utf-8', newline='').read()
ending = '\r\n' if '\r\n' in text else '\n'
if not text.endswith(ending):
    text += ending
text += SECTION.replace('\n', ending)
io.open(ROOT, 'w', encoding='utf-8', newline='').write(text)
print('appended section to', ROOT)

patch(API, [
    ('**Status:** 138 routes · **IBAC** permission catalog (147 codes / 25 modules)',
     '**Status:** 267 routes · **IBAC** permission catalog (240 codes / 32 modules)'),
    ('php artisan route:list --path=api            # 138 endpoints',
     'php artisan route:list --path=api            # 267 endpoints'),
    ('the 25 modules / 147 codes + Arabic names (single source of truth)',
     'the 32 modules / 240 codes + Arabic names (single source of truth)'),
    ('catalog (147) + settings/branding rows', 'catalog (240) + settings/branding rows'),
    ('**138 endpoint registrations** total.', '**267 endpoint registrations** total.'),
    ('the catalog — 147 rows, 25 modules', 'the catalog — 240 rows, 32 modules'),
    ('the 25 modules / 147 codes and their Arabic names', 'the 32 modules / 240 codes and their Arabic names'),
    ('the IBAC catalog (147 codes / 25 modules)', 'the IBAC catalog (240 codes / 32 modules)'),
])
