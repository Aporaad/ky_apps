# -*- coding: utf-8 -*-
"""Structural + const fixes for the finance screens (scratch patch tool)."""
import io
import os

ROOT = os.path.join('lib', 'features', 'finance')


def read(path):
    with io.open(path, 'r', encoding='utf-8', newline='') as handle:
        return handle.read()


def write(path, text):
    with io.open(path, 'w', encoding='utf-8', newline='') as handle:
        handle.write(text)


def replace_once(path, old, new, label):
    text = read(path)
    if old not in text:
        raise SystemExit('%s: missing %s' % (path, label))
    write(path, text.replace(old, new, 1))
    print('ok', label)


views = os.path.join(ROOT, 'presentation', 'screens')

for name, variable in (
    ('entry_view_screen.dart', 'entry'),
    ('voucher_view_screen.dart', 'voucher'),
):
    path = os.path.join(views, name)
    replace_once(
        path,
        "              onPressed:\n"
        "                  _busy\n"
        "                      ? null\n"
        "                      : () => detail.maybeWhen(\n"
        "                        data: _print,\n"
        "                        orElse: () => null,\n"
        "                      ),",
        "              onPressed:\n"
        "                  _busy\n"
        "                      ? null\n"
        "                      : () {\n"
        "                        final current = detail.valueOrNull;\n"
        "                        if (current != null) _print(current);\n"
        "                      },",
        name + ' print action',
    )
    replace_once(
        path,
        "              onSelected:\n"
        "                  (value) => detail.maybeWhen(\n"
        "                    data:\n"
        "                        (" + variable + ") =>\n"
        "                            value == 'pdf'\n"
        "                                ? _exportPdf(" + variable + ")\n"
        "                                : _exportExcel(" + variable + "),\n"
        "                    orElse: () => null,\n"
        "                  ),",
        "              onSelected: (value) {\n"
        "                final current = detail.valueOrNull;\n"
        "                if (current == null) return;\n"
        "                if (value == 'pdf') {\n"
        "                  _exportPdf(current);\n"
        "                } else {\n"
        "                  _exportExcel(current);\n"
        "                }\n"
        "              },",
        name + ' export action',
    )

replace_once(
    os.path.join(views, 'entry_view_screen.dart'),
    'meta: FinanceInfoGrid(financeEntryMeta(entry)),',
    'meta: FinanceInfoGrid(fields: financeEntryMeta(entry)),',
    'entry info grid',
)

replace_once(
    os.path.join(views, 'voucher_view_screen.dart'),
    'meta: FinanceInfoGrid(_meta(voucher)),',
    'meta: FinanceInfoGrid(fields: _meta(voucher)),',
    'voucher info grid',
)
replace_once(
    os.path.join(views, 'voucher_view_screen.dart'),
    'FinanceInfoGrid([',
    'FinanceInfoGrid(fields: [',
    'voucher bank info grid',
)

layout = os.path.join(ROOT, 'presentation', 'utils', 'finance_document_layout.dart')
replace_once(
    layout,
    '  final cellFont = (fontSize * 0.72).clamp(6.0, 9.0);\n\n  // قيمة كل خانة',
    '  // قيمة كل خانة',
    'unused cell font',
)
replace_once(
    layout,
    "  return pw.Row(\n"
    "    textDirection: pw.TextDirection.rtl,\n"
    "    children: [\n"
    "      cell(leftLabel, financeNumber(leftValue)),\n"
    "      pw.SizedBox(width: 4),\n"
    "      cell(rightLabel, financeNumber(rightValue)),\n"
    "      pw.SizedBox(width: 4),\n"
    "      cell(\n"
    "        balanced ? 'متوازن' : 'الفرق',\n"
    "        balanced ? 'نعم' : financeNumber(difference),\n"
    "        color: balanced ? const PdfColor.fromInt(0xFF047857) : ReportPdfColors.dangerRed,\n"
    "      ),\n"
    "    ],\n"
    "  );",
    "  // `pw.Row` لا يعرف اتجاه الصفحة: يُرسم دائماً يسار→يمين، فتُعكس الخلايا ليقع\n"
    "  // عنوان المدين في أقصى اليمين كما على الشاشة.\n"
    "  // `pw.Row` ignores the page direction and always paints left-to-right, so the cells are\n"
    "  // reversed to put the debit label at the right edge, exactly as the screen does.\n"
    "  return pw.Row(\n"
    "    children: [\n"
    "      cell(\n"
    "        balanced ? 'متوازن' : 'الفرق',\n"
    "        balanced ? 'نعم' : financeNumber(difference),\n"
    "        color: balanced ? const PdfColor.fromInt(0xFF047857) : ReportPdfColors.dangerRed,\n"
    "      ),\n"
    "      pw.SizedBox(width: 4),\n"
    "      cell(rightLabel, financeNumber(rightValue)),\n"
    "      pw.SizedBox(width: 4),\n"
    "      cell(leftLabel, financeNumber(leftValue)),\n"
    "    ],\n"
    "  );",
    'totals band direction',
)

for name in ('entry_pdf_builder.dart', 'voucher_pdf_builder.dart', 'finance_list_pdf_builder.dart'):
    replace_once(
        os.path.join(ROOT, 'presentation', 'utils', name),
        "import 'package:pdf/pdf.dart';\n",
        '',
        name + ' pdf import',
    )

replace_once(
    os.path.join(views, 'entry_view_screen.dart'),
    "import '../../data/models/finance_parse.dart';\n",
    '',
    'entry view parse import',
)
replace_once(
    os.path.join(views, 'voucher_view_screen.dart'),
    "import '../../../../core/constants/permission_codes.dart';\n",
    '',
    'voucher view perm import',
)
replace_once(
    os.path.join(views, 'finance_links.dart'),
    "import '../../data/models/finance_document_key.dart';\n",
    '',
    'links key import',
)

for name in ('entry_form_screen.dart', 'voucher_form_screen.dart'):
    path = os.path.join(views, name)
    text = read(path)
    text = text.replace('  const _LineTile({\n    super.key,\n', '  const _LineTile({\n')
    text = text.replace('  const _VoucherLineTile({\n    super.key,\n', '  const _VoucherLineTile({\n')
    write(path, text)
    print('ok', name, 'line tile key')

# ── remove `const` from any constructor call whose body reads a non-const AppColors getter ──
def strip_const_with_colors(text):
    out = []
    index = 0
    marker = 'const '
    changed = 0

    while True:
        found = text.find(marker, index)
        if found < 0:
            out.append(text[index:])
            break

        # only constructor-ish calls: `const Name(`
        call_start = found + len(marker)
        paren = text.find('(', call_start)
        name = text[call_start:paren] if paren > 0 else ''

        if paren < 0 or not name[:1].isalpha() or any(ch in name for ch in ' \n\t"\''):
            out.append(text[index:paren if paren > 0 else len(text)])
            index = paren if paren > 0 else len(text)
            continue

        depth = 0
        cursor = paren
        while cursor < len(text):
            char = text[cursor]
            if char == '(':
                depth += 1
            elif char == ')':
                depth -= 1
                if depth == 0:
                    break
            cursor += 1

        body = text[paren:cursor + 1]
        if 'AppColors.' in body or 'Theme.of(' in body:
            out.append(text[index:found])
            out.append(text[found + len(marker):cursor + 1])
            changed += 1
        else:
            out.append(text[index:cursor + 1])
        index = cursor + 1

    return ''.join(out), changed


total = 0
for folder in (views, os.path.join(ROOT, 'presentation', 'widgets')):
    for name in os.listdir(folder):
        if not name.endswith('.dart'):
            continue
        path = os.path.join(folder, name)
        text = read(path)
        updated, changed = strip_const_with_colors(text)
        if changed:
            write(path, updated)
            total += changed
            print('const pass', name, changed)

print('const removals:', total)
