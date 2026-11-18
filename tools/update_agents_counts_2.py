# -*- coding: utf-8 -*-
"""Finishes the count sweep in the API guide's quick reference (scratch doc tool)."""
import io

PATH = 'kyApp_API/AGENTS.md'
text = io.open(PATH, encoding='utf-8', newline='').read()

pairs = [
    ('seeds the 147 catalog rows and the settings/branding rows',
     'seeds the 240 catalog rows and the settings/branding rows'),
    ('# re-seed catalog(147)+settings/branding',
     '# re-seed catalog(240)+settings/branding'),
    ('Access         IBAC — APP_PERMISSIONS (147 codes / 25 modules)',
     'Access         IBAC — APP_PERMISSIONS (240 codes / 32 modules)'),
    ('Routes         138 endpoints in routes/api.php — 6 public · 6 auth-only · 126 guarded',
     'Routes         267 endpoints in routes/api.php — 6 public · 6 auth-only · 255 guarded'),
]

for old, new in pairs:
    if old not in text:
        raise SystemExit('missing %r' % old[:50])
    text = text.replace(old, new)

io.open(PATH, 'w', encoding='utf-8', newline='').write(text)
print('patched quick reference')
