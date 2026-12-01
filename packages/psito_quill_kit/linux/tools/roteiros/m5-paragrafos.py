#!/usr/bin/env python3
"""Os parágrafos do corpo de um FODT gravado pelas sondas m5-*: o texto (a
tabulação como →), o recuo esquerdo, o recuo da primeira linha e as tabulações
(posição, tipo, preenchimento) do estilo automático. Uso: m5-paragrafos.py <fodt>..."""
import sys
import xml.etree.ElementTree as ET

NS = {
    'office': 'urn:oasis:names:tc:opendocument:xmlns:office:1.0',
    'style': 'urn:oasis:names:tc:opendocument:xmlns:style:1.0',
    'text': 'urn:oasis:names:tc:opendocument:xmlns:text:1.0',
    'fo': 'urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0',
}
T = '{%s}' % NS['text']
S = '{%s}' % NS['style']
FO = '{%s}' % NS['fo']


def texto(el):
    out = el.text or ''
    for c in el:
        out += '→' if c.tag == T + 'tab' else texto(c)
        out += c.tail or ''
    return out


def estilos(root):
    d = {}
    for path in ('office:automatic-styles', 'office:styles'):
        for s in root.iterfind(path + '/style:style', NS):
            p = s.find('style:paragraph-properties', NS)
            tabs = []
            if p is not None:
                for t in p.iterfind('style:tab-stops/style:tab-stop', NS):
                    tabs.append((t.get(S + 'position'), t.get(S + 'type') or 'left',
                                 t.get(S + 'leader-text') or ''))
            d[s.get(S + 'name')] = (
                s.get(S + 'parent-style-name'),
                p.get(FO + 'margin-left') if p is not None else None,
                p.get(FO + 'text-indent') if p is not None else None,
                tabs,
            )
    return d


for arq in sys.argv[1:]:
    root = ET.parse(arq).getroot()
    d = estilos(root)
    print('==', arq.split('/')[-1])
    for p in root.iterfind('office:body/office:text/text:p', NS):
        nome = p.get(T + 'style-name')
        pai, esq, pri, tabs = d.get(nome, (None, None, None, []))
        print(f'  [{nome}<{pai}] esq={esq} 1a={pri} tabs={tabs} :: {texto(p)[:50]!r}')
