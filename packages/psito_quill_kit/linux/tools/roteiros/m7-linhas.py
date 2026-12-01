#!/usr/bin/env python3
"""M7: as cores de marca nos ladrilhos de uma sonda (o dump do lok_script).

Para cada tom saturado (blocos de 30°), conta os pixels, dá a cor média e,
no ladrilho com mais deles, a linha mais cheia relativa à altura da tinta
daquela cor (0 em cima, 1 embaixo): perto de 0,5 é o riscado; perto de 1, o
sublinhado. Uso: m7-linhas.py <pasta-dos-ladrilhos>
"""
import colorsys, sys
from collections import defaultdict
import ppm

stats = defaultdict(lambda: [0, 0, 0, 0])
per_tile = defaultdict(lambda: defaultdict(list))
for name, (w, h, px) in ppm.tiles(sys.argv[1]):
    for i in range(0, len(px), 3):
        r, g, b = px[i], px[i + 1], px[i + 2]
        hh, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
        if s < 0.35 or v < 0.25:
            continue
        k = int(hh * 12) % 12
        st = stats[k]
        st[0] += 1; st[1] += r; st[2] += g; st[3] += b
        per_tile[k][name].append((i // 3) // w)
for k, (n, r, g, b) in sorted(stats.items(), key=lambda x: -x[1][0]):
    if n < 20:
        continue
    name, ys = max(per_tile[k].items(), key=lambda x: len(x[1]))
    rows = defaultdict(int)
    for y in ys:
        rows[y] += 1
    top, bottom = min(ys), max(ys)
    full = max(rows, key=rows.get)
    rel = (full - top) / max(1, bottom - top)
    print(f'tom {k*30:3d}°: {n:6d} px, média #{r//n:02x}{g//n:02x}{b//n:02x}; '
          f'{name}: linha mais cheia {full} ({rows[full]} px), tinta {top}-{bottom}, '
          f'posição {rel:.2f}')
