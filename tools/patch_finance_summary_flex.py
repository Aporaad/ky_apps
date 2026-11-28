# -*- coding: utf-8 -*-
"""Makes the summary line un-overflowable and restores the test assertion (scratch tool)."""
import io

VIEW = 'lib/features/finance/presentation/widgets/finance_document_view_parts.dart'
text = io.open(VIEW, encoding='utf-8').read()

old = """    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '${summary.label}: ',
          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
        ),
        Text(
          summary.value,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              summary.words.trim().isEmpty ? '—' : summary.words,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    ),
"""

new = """    // الطرفان مرنان (`Flexible` + `FittedBox`): لا يفيض السطر ولو ضاقت الورقة أو كبر
    // خط المستخدم — الرقم يُصغَّر قبل أن يخرج عن الورقة، والنص كتابةً يأخذ ما بقي.
    // Both sides are elastic (`Flexible` + `FittedBox`): the line cannot overflow even on a
    // narrow sheet or at the largest text scale — the figure shrinks before leaving the paper,
    // and the words take what remains.
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Flexible(
          flex: 2,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${summary.label}: ',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
                Text(
                  summary.value,
                  textDirection: TextDirection.ltr,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              summary.words.trim().isEmpty ? '—' : summary.words,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    ),
"""

if old not in text:
    raise SystemExit('summary row anchor missing')
io.open(VIEW, 'w', encoding='utf-8').write(text.replace(old, new, 1))
print('summary line fixed')

TEST = 'test/features/finance/finance_screens_test.dart'
raw = io.open(TEST, encoding='utf-8', newline='').read()
debug = '      expect(horizontal, isEmpty);\n      // DEBUG: leave the layout exception unconsumed'
restore = '      expect(horizontal, isEmpty);\n      expect(tester.takeException(), isNull);'
if debug not in raw:
    raise SystemExit('debug marker missing')
io.open(TEST, 'w', encoding='utf-8', newline='').write(raw.replace(debug, restore, 1))
print('test assertion restored')
