#!/usr/bin/env python3
"""Os parágrafos do corpo de um FODT gravado pelas sondas c4-*: o estilo
(o automático, com o pai entre parênteses), o alinhamento e o texto. A
tabela e a nota aparecem pelo texto delas, marcadas. Uso: c4-paragrafos.py <fodt>"""
import sys
import xml.etree.ElementTree as ET

NS = {
    'office': 'urn:oasis:names:tc:opendocument:xmlns:office:1.0',
    'style': 'urn:oasis:names:tc:opendocument:xmlns:style:1.0',
    'text': 'urn:oasis:names:tc:opendocument:xmlns:text:1.0',
    'table': 'urn:oasis:names:tc:opendocument:xmlns:table:1.0',
    'fo': 'urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0',
}
T = '{%s}' % NS['text']

root = ET.parse(sys.argv[1]).getroot()
auto = {}
for s in root.iterfind('office:automatic-styles/style:style', NS):
    p = s.find('style:paragraph-properties', NS)
    auto[s.get('{%s}name' % NS['style'])] = (
        s.get('{%s}parent-style-name' % NS['style']),
        p.get('{%s}text-align' % NS['fo']) if p is not None else None,
    )


def texto(el):
    out = el.text or ''
    for c in el:
        if c.tag == T + 'note':
            out += '[nota]'
        elif c.tag == T + 's':
            out += ' '
        else:
            out += texto(c)
        out += c.tail or ''
    return out


body = root.find('office:body/office:text', NS)
for el in body:
    if el.tag in (T + 'p', T + 'h'):
        nome = el.get(T + 'style-name')
        pai, alinha = auto.get(nome, (None, None))
        estilo = f'{nome}({pai})' if pai else nome
        print(f'{estilo:28} {alinha or "":8} |{texto(el)}|')
    elif el.tag.endswith('table'):
        print('[tabela]', '/'.join(texto(p) for p in el.iter(T + 'p')))
