#!/usr/bin/env python3
"""Gera assets/emoji/emoji.tsv: todos os emojis (Unicode emoji-test.txt, na
ordem do CLDR) com o nome em português (os dados do GTK, do CLDR) e em inglês.
Roda uma vez, no desenvolvimento; o app só lê o arquivo (sem rede).

Uso: tool/gen_emoji.py
Precisa de: /usr/share/unicode/emoji/emoji-test.txt, o gresource de português
do GTK (/usr/share/gtk-3.0/emoji/pt.gresource) e o python3-gi.

Formato: linhas "@Grupo" e linhas "emoji<TAB>português<TAB>inglês[<TAB>variante
de pele clara]". A variante clara serve para trocar o tom (o 🏻 vira outro).
"""
import re, subprocess, sys
import gi
gi.require_version('GLib', '2.0')
from gi.repository import GLib

TEST = '/usr/share/unicode/emoji/emoji-test.txt'
PT = '/usr/share/gtk-3.0/emoji/pt.gresource'
LIGHT = '\U0001F3FB'
TONES = {chr(c) for c in range(0x1F3FB, 0x1F400)}

def key(s):  # sem o seletor de emoji e sem o tom claro
    return s.replace('️', '').replace(LIGHT, '')

data = subprocess.run(['gresource', 'extract', PT, '/org/gtk/libgtk/emoji/pt.data'],
                      capture_output=True, check=True).stdout
v = GLib.Variant.new_from_bytes(GLib.VariantType('a(auss)'), GLib.Bytes.new(data), False)
pt = {}
for i in range(v.n_children()):
    cps, name, _ = v.get_child_value(i).unpack()
    pt[key(''.join(chr(c) for c in cps if c))] = name

groups, order, light = [], {}, {}
group = None
for line in open(TEST, encoding='utf-8'):
    if line.startswith('# group:'):
        group = line.split(':', 1)[1].strip()
        if group != 'Component':
            groups.append((group, []))
        continue
    m = re.match(r'^([0-9A-F ]+)\s*;\s*([a-z-]+)\s*#\s*(\S+)\s+E[0-9.]+\s+(.*)$', line)
    if not m or m.group(2) != 'fully-qualified' or group == 'Component':
        continue
    ch, name = m.group(3), m.group(4)
    tones = [c for c in ch if c in TONES]
    if tones:
        if set(tones) == {LIGHT}:
            light[key(ch)] = ch
        continue
    groups[-1][1].append((ch, name))

n = 0
with open('assets/emoji/emoji.tsv', 'w', encoding='utf-8') as out:
    for g, items in groups:
        out.write(f'@{g}\n')
        for ch, en in items:
            k = key(ch)
            row = [ch, pt.get(k, en), en] + ([light[k]] if k in light else [])
            out.write('\t'.join(row) + '\n')
            n += 1
print(n, 'emojis', file=sys.stderr)
