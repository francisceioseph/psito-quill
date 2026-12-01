#!/usr/bin/env python3
"""M6: a diferença por ladrilho entre dois dumps (os pixels que diferem).
Uso: m6-compara.py <pasta> (compara 0-antes/1-depois e 1-depois/2-repaint)
"""
import os, sys
import ppm


def load(folder):
    return {n: px for n, (w, h, px) in ppm.tiles(folder)} if os.path.isdir(folder) else {}


def compare(a, b, label):
    A, B = load(a), load(b)
    total = 0
    for n in sorted(set(A) | set(B)):
        if n not in A or n not in B:
            print(f'  {label} {n}: só em {"um" if n in A else "outro"}')
            continue
        d = sum(1 for i in range(0, len(A[n]), 3) if A[n][i:i + 3] != B[n][i:i + 3])
        total += d
        if d:
            print(f'  {label} {n}: {d} pixels diferem')
    print(f'{label}: {total} pixels diferem em {len(set(A) & set(B))} ladrilhos')
    return total


base = sys.argv[1]
compare(f'{base}/0-antes', f'{base}/1-depois', 'antes→depois')
compare(f'{base}/1-depois', f'{base}/2-repaint', 'depois→repaint')
