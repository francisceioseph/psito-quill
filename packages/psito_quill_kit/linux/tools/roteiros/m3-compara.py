#!/usr/bin/env python3
"""M3: duas cópias FODT dão o mesmo documento? Tira o que muda sozinho
(os rsid, as datas, os metadados, as configurações da vista) e compara o
corpo e os estilos automáticos. Uso: m3-compara.py <a.fodt> <b.fodt>
"""
import re, sys, difflib


def norm(path):
    t = open(path, encoding='utf-8').read()
    t = re.sub(r'<office:meta>.*?</office:meta>', '', t, flags=re.S)
    t = re.sub(r'<office:settings>.*?</office:settings>', '', t, flags=re.S)
    t = re.sub(r'\s(officeooo|loext):(rsid|paragraph-rsid)="[^"]*"', '', t)
    t = re.sub(r'<text:sequence-decls>.*?</text:sequence-decls>', '', t, flags=re.S)
    body = re.search(r'<office:body>.*</office:body>', t, re.S).group(0)
    auto = re.search(r'<office:automatic-styles>.*?</office:automatic-styles>', t, re.S)
    return (auto.group(0) if auto else '') + body


a, b = norm(sys.argv[1]), norm(sys.argv[2])
if a == b:
    print('iguais')
else:
    sa = a.replace('><', '>\n<').splitlines()
    sb = b.replace('><', '>\n<').splitlines()
    for l in list(difflib.unified_diff(sa, sb, lineterm='', n=0))[:40]:
        print(l)
