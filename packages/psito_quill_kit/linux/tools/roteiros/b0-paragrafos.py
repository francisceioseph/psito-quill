"""Sonda B0 do Quill de bolso (docs/BOLSO-PLANO.md): trocar, pôr e tirar
parágrafos num documento, por uma macro, e conferir se o resto fica igual.

Uso: python3 b0-paragrafos.py <lok_script> <pasta-de-trabalho> <caso>
  aberto     a macro num documento aberto (mostra a resposta do motor)
  oculto     a macro no documento oculto (convertuno), sem outro aberto
  fundo      o mesmo, com outro documento aberto
  grande     como o aberto, no capitulo-30p.fodt, com 20 parágrafos trocados
Com "cru" no fim, o oculto e o fundo usam o ThisComponent.
Cada caso usa o seu perfil: rodam em paralelo.
"""
import re, subprocess, sys, time, zipfile
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.sax.saxutils import escape

RAIZ = Path(__file__).resolve().parents[5]
hexa = lambda s: ''.join('%04x' % int.from_bytes(s.encode('utf-16-be')[i:i + 2], 'big')
                         for i in range(0, len(s.encode('utf-16-be')), 2))

BASIC = r'''Option Explicit
Function De(h As String) As String
  Dim i As Long, s As String
  For i = 1 To Len(h) Step 4
    s = s & Chr(CLng("&H" & Mid(h, i, 4)))
  Next
  De = s
End Function
Sub Por(txt As Object, c As Object, partes As Variant, de0 As Integer)
  Dim i As Integer, f As Integer
  For i = de0 To UBound(partes)
    f = CInt(Left(partes(i), 1))
    c.collapseToEnd()
    txt.insertString(c, De(Mid(partes(i), 3)), True)
    If f And 1 Then c.CharWeight = 150 Else c.setPropertyToDefault("CharWeight")
    If f And 2 Then c.CharPosture = 2 Else c.setPropertyToDefault("CharPosture")
  Next
End Sub
REM O documento oculto não é o ThisComponent: acha pelo endereço ("" fica com
REM o ThisComponent). O diário diz o que a macro viu.
Function AcharDoc(url As String, diario As String) As Object
  Dim e As Object, d As Object, a As Integer, atual As String
  On Error Resume Next
  atual = "nenhum"
  atual = ThisComponent.getURL()
  a = FreeFile
  Open diario For Output As #a
  Print #a, "ThisComponent: " & atual
  If url = "" Then AcharDoc = ThisComponent
  e = StarDesktop.getComponents().createEnumeration()
  Do While e.hasMoreElements()
    d = e.nextElement()
    Print #a, "componente: " & d.getURL()
    If url <> "" And d.getURL() = url Then AcharDoc = d
  Loop
  Close #a
End Function
Sub Aplicar(caminho As String, url As String)
  Dim txt As Object, e As Object, ps() As Object, n As Long, a As Integer
  Dim linha As String, v As Variant, c As Object, p As Object
  Dim alvo As Object
  alvo = AcharDoc(De(url), De(caminho) & ".log")
  txt = alvo.getText()
  ReDim ps(20000)
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    ps(n) = e.nextElement() : n = n + 1
  Loop
  a = FreeFile
  Open De(caminho) For Input As #a
  Do While Not Eof(a)
    Line Input #a, linha
    v = Split(linha, ";")
    p = ps(CLng(v(1)))
    If v(0) = "T" Then
      c = txt.createTextCursorByRange(p.getStart())
      c.gotoEndOfParagraph(True)
      c.setString("")
      Por(txt, c, v, 2)
    ElseIf v(0) = "I" Then
      c = txt.createTextCursorByRange(p.getEnd())
      txt.insertControlCharacter(c, 0, False)
      c.ParaStyleName = De(v(2))
      Por(txt, c, v, 3)
    ElseIf v(0) = "D" Then
      p.dispose()
    End If
  Loop
  Close #a
End Sub
'''

def fixture(path):
    t = (Path(__file__).parent / 'dados/e13-nota.fodt').read_text()
    corpo = '''<text:h text:style-name="Heading_20_1" text:outline-level="1">A Poeira</text:h>
<text:p text:style-name="Text_20_body">Primeiro, com <text:span text:style-name="QuillItalico">itálico</text:span> e <text:span text:style-name="QuillNegrito">negrito</text:span>.</text:p>
<text:p text:style-name="Text_20_body">— Sim.</text:p>
<text:p text:style-name="Text_20_body">Com nota<text:note text:note-class="footnote"><text:note-citation>1</text:note-citation><text:note-body><text:p>O corpo da nota.</text:p></text:note-body></text:note> no meio.</text:p>
<text:p text:style-name="Direto">Recuo à mão, do escritor.</text:p>
<text:p text:style-name="Text_20_body">— Sim.</text:p>
<table:table table:name="T"><table:table-column table:number-columns-repeated="2"/><table:table-row><table:table-cell><text:p>a</text:p></table:table-cell><table:table-cell><text:p>b</text:p></table:table-cell></table:table-row></table:table>
<text:p text:style-name="Text_20_body">Com <text:bookmark text:name="m1"/>marcador e <text:a xlink:type="simple" xlink:href="quill:nota/n2">Teo</text:a>.</text:p>
<text:p text:style-name="Text_20_body">Comentado<office:annotation><dc:creator>F</dc:creator><text:p>rever</text:p></office:annotation> aqui.</text:p>
<text:list text:style-name="QuillLista"><text:list-item><text:p text:style-name="List_20_Bullet">item um</text:p></text:list-item><text:list-item><text:p text:style-name="List_20_Bullet">item dois</text:p></text:list-item></text:list>
<text:p text:style-name="Text_20_body">Sai daqui.</text:p>
<text:p text:style-name="Text_20_body">O último.</text:p>
'''
    t = re.sub(r'<office:text>.*</office:text>', lambda _: '<office:text>' + corpo + '</office:text>', t, flags=re.S)
    t = t.replace('<office:document ', '<office:document xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:dc="http://purl.org/dc/elements/1.1/" ', 1)
    t = t.replace('<office:automatic-styles>', '<office:automatic-styles><style:style style:name="Direto" style:family="paragraph" style:parent-style-name="Text_20_body"><style:paragraph-properties fo:margin-left="2cm" fo:text-align="center"/></style:style>', 1)
    path.write_text(t)

def perfil(w):
    b = w / 'perfil-lo/user/basic'
    (b / 'Bolso').mkdir(parents=True, exist_ok=True)
    (b / 'Standard').mkdir(exist_ok=True)
    dt = lambda n, d: f'<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE {n} PUBLIC "-//OpenOffice.org//DTD OfficeDocument 1.0//EN" "{d}">\n'
    lib = 'xmlns:library="http://openoffice.org/2000/library"'
    for nome, el in (('Standard', ''), ('Bolso', '<library:element library:name="M"/>')):
        (b / nome / 'script.xlb').write_text(dt('library:library', 'library.dtd') + f'<library:library {lib} library:name="{nome}" library:readonly="false" library:passwordprotected="false">{el}</library:library>')
    (b / 'Bolso/M.xba').write_text(dt('script:module', 'module.dtd') + '<script:module xmlns:script="http://openoffice.org/2000/script" script:name="M" script:language="StarBasic">' + escape(BASIC, {'"': '&quot;'}) + '</script:module>')
    (b / 'script.xlc').write_text(dt('library:libraries', 'libraries.dtd') + f'<library:libraries {lib} xmlns:xlink="http://www.w3.org/1999/xlink"><library:library library:name="Standard" library:link="false"/><library:library library:name="Bolso" library:link="false"/></library:libraries>')

def corpo(odt):
    """Cada elemento do corpo, com os estilos automáticos resolvidos."""
    r = ET.fromstring(zipfile.ZipFile(odt).read('content.xml'))
    curto = lambda s: re.sub(r'\{[^}]*?[:/]([^:/}]+)(?::[\d.]+)?\}', r'\1:', s)
    est = {}
    for a in r.iter():
        if curto(a.tag).endswith('automatic-styles'):
            for s in a:
                at = {curto(k): v for k, v in s.attrib.items()}
                nome = at.pop('style:name', None)
                filhos = [(curto(x.tag), sorted((curto(k), v) for k, v in x.attrib.items() if 'rsid' not in k)) for x in s.iter() if x is not s]
                filhos = [f for f in filhos if f[1]]
                est[nome] = at.get('style:parent-style-name', '-') + '|' + repr(filhos) if at.get('style:family') in ('text', 'paragraph') else 'auto'
    def ver(x):
        # A paginação que o motor recalcula, não o texto.
        if curto(x.tag) == 'text:soft-page-break': return ''
        at = []
        for k, v in sorted(x.attrib.items()):
            k = curto(k)
            if k == 'namespace:id' or 'rsid' in k or k in ('id', 'office:name') or k.endswith(':id'): continue
            at.append((k, est.get(v, v) if k.endswith('style-name') else v))
        dentro = (x.text or '') + ''.join(ver(f) + (f.tail or '') for f in x)
        # Um trecho só com o rsid (o número da edição) não é formatação.
        if curto(x.tag) == 'text:span' and all(v in ('-|[]',) for _, v in at): return dentro
        return f'<{curto(x.tag)} {at}>{dentro}</>'
    out = []
    t = next(x for x in r.iter() if curto(x.tag) == 'office:text')
    for x in t:
        nome = curto(x.tag)
        if nome == 'text:sequence-decls': continue
        if nome == 'text:list': out += [ver(p) for i in x for p in i]
        else: out.append(ver(x))
    return out

def main():
    exe, w, caso = sys.argv[1], Path(sys.argv[2]).resolve() / sys.argv[3], sys.argv[3]
    w.mkdir(parents=True, exist_ok=True)
    perfil(w)
    src = w / 'src.fodt'
    grande = caso == 'grande'
    if grande: src.write_bytes((RAIZ / 'test/fixtures/capitulo-30p.fodt').read_bytes())
    else: fixture(src)
    def roda(roteiro, limite=15):
        t0 = time.time()
        try:
            r = subprocess.run([exe, str(w)], input=roteiro, capture_output=True, text=True, timeout=limite)
            return r.stdout + r.stderr[-600:], time.time() - t0
        except subprocess.TimeoutExpired as e:
            return (e.stdout or b'').decode() + '\n[SEM RESPOSTA em %d s]' % limite, limite
    roda(f'convert {src} {w}/base.odt odt\nwait 300\n')
    # Num perfil novo, o motor troca a lista de bibliotecas ao ligar.
    perfil(w)
    base = corpo(w / 'base.odt')
    if grande:
        alvos = [i for i, p in enumerate(base) if p.startswith('<text:p') and len(p) > 200][:20]
        ops = [('T', i, f'0:{hexa("Trocado %d — “ação”." % i)}') for i in alvos]
    else:
        i = lambda t: next(k for k, p in enumerate(base) if t in p)
        ops = [('T', 5, '0:' + hexa('— Não 😀, '), '2:' + hexa('nunca'), '1:' + hexa(' mais.')),
               ('I', 1, hexa('Text body'), '0:' + hexa('Um parágrafo novo.')),
               ('T', i('Recuo'), '0:' + hexa('Recuo mantido, texto novo.')),
               ('D', i('Sai daqui'))]
    ops.sort(key=lambda o: -o[1])
    (w / 'ops.txt').write_text(''.join(';'.join(map(str, o)) + '\n' for o in ops))
    alvo = '' if caso in ('aberto', 'grande') or 'cru' in sys.argv else f'file://{w}/base.odt'
    (w / 'ops.txt.log').unlink(missing_ok=True)
    cmd = f'macro:///Bolso.M.Aplicar("{hexa(str(w / "ops.txt"))}","{hexa(alvo)}")'
    novo = w / 'novo.odt'
    novo.unlink(missing_ok=True)
    if caso in ('aberto', 'grande'):
        out, dt = roda(f'open {w}/base.odt\ntime {cmd}\nwait 500\nsave {novo} odt\nclose\n')
    elif caso == 'oculto':
        out, dt = roda(f'convertuno {w}/base.odt {novo} odt {cmd}\nwait 300\n')
    else:
        (w / 'outro.odt').write_bytes((w / 'base.odt').read_bytes())
        out, dt = roda(f'open {w}/outro.odt\nconvertuno {w}/base.odt {novo} odt {cmd}\nwait 300\nsave {w}/outro-depois.odt odt\nclose\n')
        d = w / 'outro-depois.odt'
        if d.exists(): print('o documento aberto ficou igual:', corpo(d) == base)
    print(f'== {caso}: {dt:.1f} s')
    for l in out.splitlines():
        if re.search(r'\[16\]|\[10007\]|SEM|erro|tempo|RESPOSTA', l): print('  ', re.sub(r'[0-9a-f]{40,}', '…', l)[:300])
    log = w / 'ops.txt.log'
    print(log.read_text() if log.exists() else 'a macro não rodou')
    if not novo.exists(): return print('NÃO GRAVOU')
    depois = corpo(novo)
    esperado = list(base)
    for o in ops:
        if o[0] == 'D': esperado.pop(o[1])
        elif o[0] == 'I': esperado.insert(o[1] + 1, 'NOVO')
        else: esperado[o[1]] = 'TROCADO'
    print('elementos:', len(base), '->', len(depois), 'esperado', len(esperado))
    dif = [(k, a, b) for k, (a, b) in enumerate(zip(esperado, depois)) if a not in ('NOVO', 'TROCADO') and a != b]
    print('intocados que mudaram:', len(dif))
    for k, a, b in dif[:4]: print('  antes ', k, a[:160]); print('  depois', k, b[:160])
    if not grande:
        for k, a in enumerate(esperado):
            if a in ('NOVO', 'TROCADO') and k < len(depois): print('  ', a, depois[k][:420])

main()
