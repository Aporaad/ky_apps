# -*- coding: utf-8 -*-
"""Derives the entry form's mode from the loaded entry (closing vs journal) (scratch tool)."""
import io

PATH = 'lib/features/finance/presentation/screens/entry_form_screen.dart'
text = io.open(PATH, encoding='utf-8').read()

if '_loadedMode' in text:
    raise SystemExit('already patched')

text = text.replace('  int _nextLineId = 0;', '''  int _nextLineId = 0;

  /// الوضع الحقيقي: يُقرأ من القيد المحمَّل عند التعديل، فقيد الإقفال يُعدَّل بإقفاله لا كيومية
  /// The real mode: read from the loaded entry when editing, so a closing entry is edited as a
  /// closing entry rather than as a journal one.
  ///
  /// ── المستدعي يعرف الحالة (مرحل/مؤقت) لا النوع؛ النوع لا يظهر إلا في تفاصيل القيد.
  /// ── The caller knows the status (posted/temporary), not the type; the type only appears in
  ///    the entry detail.
  EntryFormMode? _loadedMode;

  EntryFormMode get _mode => _loadedMode ?? widget.mode;''', 1)

text = text.replace('widget.mode', '_mode')
# الحقل الجديد نفسه لا يُستبدل (لم يكن فيه widget.mode أصلاً) لكن الحماية من التكرار:
text = text.replace('_loadedMode ?? _mode', '_loadedMode ?? widget.mode')

text = text.replace('''      final data = EntryFormData.fromDetail(detail);
      _details.text = data.details;''', '''      final data = EntryFormData.fromDetail(detail);
      _loadedMode = data.mode;
      _details.text = data.details;''', 1)

io.open(PATH, 'w', encoding='utf-8', newline='').write(text)
print('patched mode derivation')
