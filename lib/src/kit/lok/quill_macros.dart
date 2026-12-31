// As macros do Quill (D-090): uma biblioteca Basic no perfil do LibreOffice
// que é só do Quill, para o que a 24.2 só faz por uma janela do motor (que
// trava o LOK): o sumário, a tabela de figuras, o índice remissivo, a legenda,
// a referência a um título e ir a um marcador (o `.uno:JumpToMark` não vai).
//
// O `DisableMacrosExecution` do perfil (D-041) continua travando as macros
// dos documentos; as da biblioteca do perfil ("Minhas macros") rodam. O Quill
// regrava a biblioteca ao ligar: não edite o perfil à mão.
//
// Os argumentos vão no próprio endereço (`macro:///Lib.Módulo.Sub(args)`), que
// o Basic avalia como uma chamada, todos como texto (os sim e não são "1" e
// "0", para um `Integer`). Nada que a pessoa escreveu vai como texto
// ali: os textos vão em hexadecimal (`basicHex`, decodificado pelo `De`), e o
// resto são números e nomes que o Quill gera.
library;

/// O nome da biblioteca no perfil.
const quillMacroLibrary = 'PsitoQuill';

/// O módulo das referências.
const quillMacroModule = 'Referencias';

/// O endereço que o `postUnoCommand` despacha.
String quillMacro(String sub, [List<Object> args = const []]) {
  final parts = [
    for (final a in args)
      switch (a) {
        // Tudo entre aspas: na 24.2, um número sem aspas antes de um texto
        // entre aspas faz a chamada não acontecer; o Basic converte o texto.
        int() => '"$a"',
        bool() => a ? '"1"' : '"0"',
        MacroText(:final text) => '"${basicHex(text)}"',
        MacroName(:final name) => '"$name"',
        MacroOps(:final ops) => '"$ops"',
        _ => throw ArgumentError.value(
          a,
          'args',
          'só int, bool, MacroText, MacroName e MacroOps',
        ),
      },
  ];
  return 'macro:///$quillMacroLibrary.$quillMacroModule.$sub(${parts.join(',')})';
}

/// Um texto da pessoa (ou da tradução): vai em hexadecimal.
class MacroText {
  const MacroText(this.text);
  final String text;
}

/// Um nome que o Quill gera (a categoria, o nome do marcador de um título):
/// só letras sem acento, números e `_`.
class MacroName {
  MacroName(this.name) {
    if (!RegExp(r'^[A-Za-z0-9_]+$').hasMatch(name)) {
      throw ArgumentError.value(name, 'name');
    }
  }
  final String name;
}

/// As trocas de parágrafos (`paragraph_ops.dart`): letras, números, `;`, `:`,
/// `|` e `-` (o -1, antes do primeiro), com os textos da pessoa já em hexadecimal.
class MacroOps {
  MacroOps(this.ops) {
    if (!RegExp(r'^[A-Za-z0-9;:|-]*$').hasMatch(ops)) {
      throw ArgumentError('as trocas têm um caractere de fora');
    }
  }
  final String ops;
}

/// Cada unidade UTF-16 em 4 dígitos hexadecimais (o `Chr` do Basic volta;
/// o `ChrW` só existe no modo VBA).
String basicHex(String s) =>
    [for (final u in s.codeUnits) u.toRadixString(16).padLeft(4, '0')].join();

/// O `script.xlb` da biblioteca.
const quillMacroLibraryXml =
    '''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE library:library PUBLIC "-//OpenOffice.org//DTD OfficeDocument 1.0//EN" "library.dtd">
<library:library xmlns:library="http://openoffice.org/2000/library" library:name="$quillMacroLibrary" library:readonly="false" library:passwordprotected="false">
 <library:element library:name="$quillMacroModule"/>
</library:library>
''';

/// O módulo, como o LibreOffice grava (`.xba`, o Basic escapado em XML).
String quillMacroModuleXml() =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '<!DOCTYPE script:module PUBLIC "-//OpenOffice.org//DTD OfficeDocument 1.0//EN" "module.dtd">\n'
    '<script:module xmlns:script="http://openoffice.org/2000/script" script:name="$quillMacroModule" script:language="StarBasic">'
    '${_xmlEscape(_basic)}</script:module>\n';

String _xmlEscape(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

// O Basic. As constantes da API vão como números (o Basic não conhece os
// nomes sem o `com.sun.star...` inteiro): ReferenceFieldSource.BOOKMARK = 2,
// ControlCharacter.PARAGRAPH_BREAK = 0.
const _basic = r'''
REM Psito Quill: as referências (D-090). O Quill regrava este módulo ao ligar.
Option Explicit

REM O copiar e colar do Quill (D-097): a seleção copiada, guardada para colar
REM em qualquer aba. A área de transferência do LOK é de cada vista, e o
REM getClipboard das vistas que existiam num fechamento de documento volta
REM vazio (24.2).
Global QuillArea As Object

Sub Copiar()
  QuillArea = ThisComponent.getCurrentController().getTransferable()
End Sub

Sub Colar()
  If IsNull(QuillArea) Then Exit Sub
  ThisComponent.getCurrentController().insertTransferable(QuillArea)
End Sub

REM O colar que mescla (D-151): o texto e as marcas entram no parágrafo do
REM cursor, com o estilo, a fonte e o tamanho dali. Um Ctrl+Z desfaz. Os
REM parágrafos vêm como no AplicarParagrafos; o PorTrechos põe as marcas.
Sub ColarMesclado(trocas As String)
  Dim vc As Object, txt As Object, c As Object, gestor As Object
  Dim linhas As Variant, k As Long
  vc = ThisComponent.getCurrentController().getViewCursor()
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("Colar")
  On Error Goto Fim
  If Not vc.isCollapsed() Then vc.setString("")
  txt = vc.getText()
  c = txt.createTextCursorByRange(vc.getEnd())
  linhas = Split(trocas, "|")
  For k = 0 To UBound(linhas)
    If k > 0 Then
      c.collapseToEnd()
      txt.insertControlCharacter(c, 0, False)
    End If
    PorTrechos(txt, c, Split(linhas(k), ";"))
  Next k
  vc.gotoRange(c.getEnd(), False)
Fim:
  gestor.leaveUndoContext()
End Sub

REM A cena nova (D-079, C4): por parágrafos, pela API do texto, e não pelas
REM linhas da tela (o .uno:GoUp e o GoDown caíam noutro lugar com o
REM parágrafo quebrado em linhas). O parágrafo não se divide: vazio, ele vira
REM a cena; com texto, a cena vem depois dele. Embaixo, um parágrafo vazio
REM com o cursor. Tudo num contexto de desfazer: um Ctrl+Z tira a cena
REM inteira. Fora do corpo do texto (tabela, nota, cabeçalho, quadro), não faz
REM nada: o Quill confere pela cópia seguinte.
REM separador e estilo em hexadecimal (o estilo é o sceneStyleName do Dart).
Sub NovaCena(separador As String, estilo As String)
  Dim doc As Object, vc As Object, txt As Object, c As Object, gestor As Object
  Dim seguinte As String
  doc = ThisComponent
  vc = doc.getCurrentController().getViewCursor()
  txt = doc.getText()
  If Not EqualUnoObjects(vc.getText(), txt) Then Exit Sub
  gestor = doc.getUndoManager()
  gestor.enterUndoContext("NovaCena")
  On Error Goto Fim
  c = txt.createTextCursorByRange(vc.getEnd())
  c.gotoStartOfParagraph(False)
  c.gotoEndOfParagraph(True)
  REM O parágrafo de baixo nasce no estilo que viria depois do de onde a
  REM pessoa saiu (o "estilo seguinte", como o Enter), sem o centralizado da
  REM cena.
  seguinte = doc.getStyleFamilies().getByName("ParagraphStyles").getByName(c.ParaStyleName).FollowStyle
  If c.getString() = "" Then
    txt.insertString(c, De(separador), True)
  Else
    c.collapseToEnd()
    txt.insertControlCharacter(c, 0, False)
    txt.insertString(c, De(separador), False)
  End If
  c.ParaStyleName = De(estilo)
  c.gotoEndOfParagraph(False)
  txt.insertControlCharacter(c, 0, False)
  c.ParaStyleName = seguinte
  vc.gotoRange(c, False)
Fim:
  gestor.leaveUndoContext()
End Sub

REM Troca a seleção por um texto (os sinônimos, D-124). O texto entra no fim
REM dela, para herdar o negrito e o itálico, e só então ela sai: o setString
REM no lugar pega a formatação de antes da palavra. Um Ctrl+Z desfaz.
Sub Trocar(texto As String)
  Dim vc As Object, txt As Object, c As Object, gestor As Object, n As Long
  vc = ThisComponent.getCurrentController().getViewCursor()
  If vc.isCollapsed() Then Exit Sub
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("Trocar")
  On Error Goto Fim
  txt = vc.getText()
  n = Len(vc.getString())
  c = txt.createTextCursorByRange(vc.getStart())
  txt.insertString(txt.createTextCursorByRange(vc.getEnd()), De(texto), False)
  c.goRight(n, True)
  c.setString("")
  c.goRight(Len(De(texto)), False)
  vc.gotoRange(c, False)
Fim:
  gestor.leaveUndoContext()
End Sub

Function De(h As String) As String
  Dim s As String, i As Long
  s = ""
  For i = 1 To Len(h) Step 4
    s = s & Chr(CLng("&H" & Mid(h, i, 4)))
  Next i
  De = s
End Function

Function Normal(s As String) As String
  Dim r As String
  r = Replace(Replace(Replace(s, Chr(9), " "), Chr(10), " "), Chr(13), " ")
  Do While InStr(r, "  ") > 0
    r = Replace(r, "  ", " ")
  Loop
  Normal = Trim(r)
End Function

REM Põe o índice no começo do parágrafo do cursor e o preenche.
Sub Inserir(idx As Object)
  Dim vc As Object, c As Object
  vc = ThisComponent.getCurrentController().getViewCursor()
  c = vc.getText().createTextCursorByRange(vc.getStart())
  vc.getText().insertTextContent(c, idx, False)
  idx.update()
End Sub

Sub Sumario(titulo As String, niveis As Integer)
  Dim idx As Object
  idx = ThisComponent.createInstance("com.sun.star.text.ContentIndex")
  idx.Title = De(titulo)
  idx.CreateFromOutline = True
  idx.Level = niveis
  Inserir(idx)
End Sub

Sub Figuras(titulo As String, categoria As String)
  Dim idx As Object
  idx = ThisComponent.createInstance("com.sun.star.text.IllustrationsIndex")
  idx.Title = De(titulo)
  idx.CreateFromLabels = True
  idx.LabelCategory = categoria
  Inserir(idx)
End Sub

Sub Remissivo(titulo As String)
  Dim idx As Object
  idx = ThisComponent.createInstance("com.sun.star.text.DocumentIndex")
  idx.Title = De(titulo)
  idx.UseAlphabeticalSeparators = True
  idx.UseCombinedEntries = True
  Inserir(idx)
End Sub

REM Todos os índices e os campos (o .uno:UpdateAllIndexes trava a edição
REM depois, numa aba aberta da 24.2).
Sub Atualizar()
  Dim all As Object, i As Long
  all = ThisComponent.getDocumentIndexes()
  For i = 0 To all.getCount() - 1
    all.getByIndex(i).update()
  Next i
  ThisComponent.getTextFields().refresh()
End Sub

Sub Marcar(r As Object)
  Dim m As Object
  m = ThisComponent.createInstance("com.sun.star.text.DocumentIndexMark")
  r.getText().insertTextContent(r, m, True)
End Sub

REM A seleção vira uma entrada do índice remissivo; com todas, cada
REM ocorrência da palavra (inteira, com as mesmas maiúsculas).
Sub MarcarEntrada(todas As Integer)
  Dim sel As Object, r As Object, d As Object, found As Object, i As Long
  sel = ThisComponent.getCurrentController().getSelection()
  If IsNull(sel) Then Exit Sub
  If Not sel.supportsService("com.sun.star.text.TextRanges") Then Exit Sub
  r = sel.getByIndex(0)
  If Trim(r.getString()) = "" Then Exit Sub
  If todas <> 0 Then
    d = ThisComponent.createSearchDescriptor()
    d.SearchString = r.getString()
    d.SearchCaseSensitive = True
    d.SearchWords = True
    found = ThisComponent.findAll(d)
    For i = 0 To found.getCount() - 1
      Marcar(found.getByIndex(i))
    Next i
  Else
    Marcar(r)
  End If
End Sub

REM A legenda num parágrafo novo, no estilo Legenda: depois do parágrafo da
REM imagem selecionada, ou depois da tabela do cursor: "Figura 1: " e o
REM cursor no fim. O número é o campo de sequência do .uno:InsertField, que
REM o motor calcula (o da API fica sem número), pelo nome que a interface
REM do motor mostra (sequencia: "Figura", "Tabela"; o motor abre tudo em
REM pt-BR); por esse nome, ele entra na sequência que o LibreOffice já tem.
Sub Legenda(rotulo As String, sequencia As String)
  Dim doc As Object, ctl As Object, sel As Object, vc As Object
  Dim a As Object, t As Object, c As Object, n As Object, en As Object, el As Object
  Dim depois As Boolean, imagem As Boolean, a2(3) As New com.sun.star.beans.PropertyValue
  doc = ThisComponent
  ctl = doc.getCurrentController()
  sel = ctl.getSelection()
  vc = ctl.getViewCursor()
  If Not IsNull(sel) Then
    If sel.supportsService("com.sun.star.text.TextContent") And Not sel.supportsService("com.sun.star.text.TextRanges") Then
      a = sel.getAnchor()
    ElseIf sel.supportsService("com.sun.star.drawing.ShapeCollection") Then
      a = sel.getByIndex(0).getAnchor()
    End If
  End If
  imagem = Not (IsNull(a) Or IsEmpty(a))
  If Not imagem Then
    REM A tabela do cursor: um parágrafo vazio antes do que vem depois dela.
    If IsEmpty(vc.TextTable) Then Exit Sub
    t = vc.TextTable
    en = doc.getText().createEnumeration()
    depois = False
    Do While en.hasMoreElements()
      el = en.nextElement()
      If depois Then
        c = el.getText().createTextCursorByRange(el.getStart())
        el.getText().insertControlCharacter(c, 0, False)
        c.gotoPreviousParagraph(False)
        Exit Do
      End If
      If el.supportsService("com.sun.star.text.TextTable") Then depois = EqualUnoObjects(el, t)
    Loop
    If IsNull(c) Then Exit Sub
  Else
    REM Depois do parágrafo da imagem, sem partir ele nem apagar nada:
    REM partir no fim de um parágrafo vazio levaria a âncora (e um marcador
    REM no mesmo ponto) para o parágrafo novo. Com um parágrafo depois, um
    REM vazio antes dele; no fim do texto, um acrescentado.
    c = a.getText().createTextCursorByRange(a.getStart())
    c.gotoEndOfParagraph(False)
    n = c.getText().createTextCursorByRange(c)
    If n.gotoNextParagraph(False) And IsEmpty(n.TextTable) = IsEmpty(c.TextTable) Then
      n.getText().insertControlCharacter(n, 0, False)
      n.gotoPreviousParagraph(False)
      c = n
    ElseIf Not n.gotoNextParagraph(False) Then
      c.getText().finishParagraph(Array())
      c = c.getText().createTextCursorByRange(c.getText().getEnd())
    Else
      REM Uma tabela logo depois: parte no fim do parágrafo da imagem.
      c.getText().insertControlCharacter(c, 0, False)
    End If
  End If
  c.ParaStyleName = "Caption"
  c.getText().insertString(c, De(rotulo) & " ", False)
  REM Com a imagem selecionada, o cursor de vista não vai a um trecho: a
  REM seleção nova (o cursor no fim da legenda) tira a da imagem. O motor
  REM troca para o modo de texto num temporizador (uns 150 ms na sonda):
  REM sem o Wait, o campo não entra.
  ctl.select(c)
  If imagem Then Wait 500
  a2(0).Name = "Type" : a2(0).Value = CInt(23)
  a2(1).Name = "Name" : a2(1).Value = sequencia
  a2(2).Name = "Content" : a2(2).Value = sequencia & "+1"
  a2(3).Name = "Format" : a2(3).Value = CLng(4)
  createUnoService("com.sun.star.frame.DispatchHelper").executeDispatch(ctl.getFrame(), ".uno:InsertField", "", 0, a2())
  vc.getText().insertString(vc, ": ", False)
End Sub

REM O marcador de referência do título (um __RefHeading__, como o do
REM LibreOffice): o que ele já tem, ou um novo com o nome.
Function MarcaDoTitulo(p As Object, nova As String) As String
  Dim doc As Object, en As Object, por As Object, b As Object, c As Object, nome As String
  doc = ThisComponent
  REM Os __RefHeading__ não entram no getBookmarks(): pelas porções do
  REM parágrafo. A 24.2 aceita um só por título.
  en = p.createEnumeration()
  Do While en.hasMoreElements()
    por = en.nextElement()
    If por.TextPortionType = "Bookmark" Then
      nome = por.Bookmark.getName()
      If Left(nome, 14) = "__RefHeading__" Then
        MarcaDoTitulo = nome
        Exit Function
      End If
    End If
  Loop
  b = doc.createInstance("com.sun.star.text.Bookmark")
  b.setName(nova)
  c = p.getText().createTextCursorByRange(p.getStart())
  c.gotoEndOfParagraph(True)
  p.getText().insertTextContent(c, b, True)
  MarcaDoTitulo = nova
End Function

REM A referência ao título número indice (na ordem do texto, sem os
REM vazios), conferida pelo texto: se não bate, o primeiro com o texto.
Sub RefTitulo(indice As Long, texto As String, nova As String, parte As Integer)
  Dim doc As Object, en As Object, el As Object, alvo As Object, f As Object, vc As Object
  Dim quer As String, n As Long, porTexto As Object, noIndice As Object
  doc = ThisComponent
  quer = Normal(De(texto))
  en = doc.getText().createEnumeration()
  n = 0
  Do While en.hasMoreElements()
    el = en.nextElement()
    If el.supportsService("com.sun.star.text.Paragraph") Then
      If el.OutlineLevel > 0 And Normal(el.getString()) <> "" Then
        If n = indice Then noIndice = el
        If IsNull(porTexto) Or IsEmpty(porTexto) Then
          If Normal(el.getString()) = quer Then porTexto = el
        End If
        n = n + 1
      End If
    End If
  Loop
  If Not (IsNull(noIndice) Or IsEmpty(noIndice)) Then
    If Normal(noIndice.getString()) = quer Then alvo = noIndice
  End If
  If IsNull(alvo) Or IsEmpty(alvo) Then alvo = porTexto
  If IsNull(alvo) Or IsEmpty(alvo) Then alvo = noIndice
  If IsNull(alvo) Or IsEmpty(alvo) Then Exit Sub
  f = doc.createInstance("com.sun.star.text.textfield.GetReference")
  f.ReferenceFieldSource = 2
  f.SourceName = MarcaDoTitulo(alvo, nova)
  f.ReferenceFieldPart = parte
  vc = doc.getCurrentController().getViewCursor()
  vc.getText().insertTextContent(vc, f, True)
  doc.getTextFields().refresh()
End Sub

Sub IrMarcador(nome As String)
  Dim bms As Object
  bms = ThisComponent.getBookmarks()
  If Not bms.hasByName(De(nome)) Then Exit Sub
  ThisComponent.getCurrentController().getViewCursor().gotoRange(bms.getByName(De(nome)).getAnchor(), False)
End Sub

REM O parágrafo e as propriedades do documento (D-091). Um cursor de texto
REM sobre a seleção: as propriedades valem para cada parágrafo dela.
Function Trecho() As Object
  Dim vc As Object
  vc = ThisComponent.getCurrentController().getViewCursor()
  Trecho = vc.getText().createTextCursorByRange(vc)
End Function

REM Não adicionar intervalo entre parágrafos do mesmo estilo.
Sub Intervalo(liga As Integer)
  Trecho().ParaContextMargin = (liga = 1)
End Sub

REM Os lados (1 em cima, 2 embaixo, 4 à esquerda, 8 à direita), a largura e
REM a distância do texto em 1/100 mm, a cor em RGB. Só o BorderLine2 com o
REM LineWidth vale na 24.2, e os nomes são os sem "Para" (TopBorder...).
Sub Bordas(lados As Integer, largura As Long, cor As Long, distancia As Long)
  Dim c As Object
  Dim b As New com.sun.star.table.BorderLine2
  Dim n As New com.sun.star.table.BorderLine2
  c = Trecho()
  b.Color = cor
  b.LineWidth = largura
  b.LineStyle = 0
  If (lados And 1) <> 0 Then c.TopBorder = b Else c.TopBorder = n
  If (lados And 2) <> 0 Then c.BottomBorder = b Else c.BottomBorder = n
  If (lados And 4) <> 0 Then c.LeftBorder = b Else c.LeftBorder = n
  If (lados And 8) <> 0 Then c.RightBorder = b Else c.RightBorder = n
  If lados = 0 Then c.BorderDistance = 0 Else c.BorderDistance = distancia
End Sub

REM As tabulações: "n_posição_alinhamento_preenchimento_..." (a posição em
REM 1/100 mm; o alinhamento do TabAlign; o preenchimento, o código do
REM caractere). Com n = 0, voltam as do estilo.
Sub Tabulacoes(spec As String)
  Dim c As Object, p As Variant, n As Integer, i As Integer
  c = Trecho()
  p = Split(spec, "_")
  n = CInt(p(0))
  If n = 0 Then
    c.setPropertyToDefault("ParaTabStops")
    Exit Sub
  End If
  Dim t(n - 1) As New com.sun.star.style.TabStop
  For i = 0 To n - 1
    t(i).Position = CLng(p(1 + 3 * i))
    t(i).Alignment = CInt(p(2 + 3 * i))
    t(i).FillChar = CInt(p(3 + 3 * i))
    t(i).DecimalChar = 44
  Next i
  c.ParaTabStops = t()
End Sub

REM As tabulações por diferença (D-102): uma a mais, uma a menos ou uma que
REM anda, em cada parágrafo do trecho, mantendo as outras com o preenchimento
REM delas. A posição em 1/100 mm; a folga de 0,5 mm acha "a mesma" posição.
REM O ParaTabStops devolve também a tabulação padrão do documento (alinhamento
REM 4, DEFAULT, a 1,25 cm): gravá-la como tabulação do parágrafo faz o Tab cair
REM nela em vez de na que a pessoa pôs (a sonda m5-medida). Ela fica de fora.
Function Refazer(tabs As Variant, tira As Long, poe As Long, comNova As Boolean, alinhamento As Integer, preenchimento As Integer) As Variant
  Dim i As Long, k As Long, m As Long
  m = 0
  For i = 0 To UBound(tabs)
    If Meu(tabs(i), tira, poe) Then m = m + 1
  Next i
  k = m
  If comNova Then k = m + 1
  If k = 0 Then
    Refazer = Array()
    Exit Function
  End If
  Dim r(k - 1) As New com.sun.star.style.TabStop
  m = 0
  For i = 0 To UBound(tabs)
    If Meu(tabs(i), tira, poe) Then
      r(m).Position = tabs(i).Position
      r(m).Alignment = tabs(i).Alignment
      r(m).FillChar = tabs(i).FillChar
      r(m).DecimalChar = tabs(i).DecimalChar
      m = m + 1
    End If
  Next i
  If comNova Then
    r(m).Position = poe
    r(m).Alignment = alinhamento
    r(m).FillChar = preenchimento
    r(m).DecimalChar = 44
  End If
  Refazer = r()
End Function

REM A tabulação de verdade (não a padrão) que não é de nenhuma das posições.
Function Meu(t As Object, tira As Long, poe As Long) As Boolean
  Meu = (t.Alignment <> 4) And (Abs(t.Position - tira) > 50) And (Abs(t.Position - poe) > 50)
End Function

REM O índice da tabulação na posição (com a folga), ou -1.
Function Achar(tabs As Variant, posicao As Long) As Long
  Dim i As Long
  Achar = -1
  For i = 0 To UBound(tabs)
    If tabs(i).Alignment <> 4 And Abs(tabs(i).Position - posicao) <= 50 Then
      Achar = i
      Exit Function
    End If
  Next i
End Function

REM O cursor de texto no começo do parágrafo. As tabulações mudadas pelo
REM próprio parágrafo (o objeto da enumeração) não refazem a linha no motor
REM aberto (a sonda m5-medida: o Tab cai na grade padrão até recarregar); pelo
REM cursor, sim.
Function Cursor(p As Object) As Object
  Cursor = p.getText().createTextCursorByRange(p.getStart())
End Function

REM Põe uma tabulação em cada parágrafo do trecho. Se já há uma ali, ela
REM troca de tipo.
Sub PorTabulacao(posicao As Long, alinhamento As Integer, preenchimento As Integer)
  Dim e As Object, p As Object, gestor As Object
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("PorTabulacao")
  e = Trecho().createEnumeration()
  Do While e.hasMoreElements()
    p = e.nextElement()
    If p.supportsService("com.sun.star.text.Paragraph") Then
      Cursor(p).ParaTabStops = Refazer(p.ParaTabStops, posicao, posicao, True, alinhamento, preenchimento)
    End If
  Loop
  gestor.leaveUndoContext()
End Sub

REM Tira a tabulação dessa posição de cada parágrafo do trecho.
Sub TirarTabulacao(posicao As Long)
  Dim e As Object, p As Object, gestor As Object
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("TirarTabulacao")
  e = Trecho().createEnumeration()
  Do While e.hasMoreElements()
    p = e.nextElement()
    If p.supportsService("com.sun.star.text.Paragraph") Then
      If Achar(p.ParaTabStops, posicao) >= 0 Then
        Cursor(p).ParaTabStops = Refazer(p.ParaTabStops, posicao, posicao, False, 0, 32)
      End If
    End If
  Loop
  gestor.leaveUndoContext()
End Sub

REM Anda com a tabulação de uma posição a outra, com o mesmo tipo e o mesmo
REM preenchimento, num grupo de desfazer só.
Sub MoverTabulacao(de As Long, para As Long)
  Dim e As Object, p As Object, gestor As Object, tabs As Variant, i As Long
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("MoverTabulacao")
  e = Trecho().createEnumeration()
  Do While e.hasMoreElements()
    p = e.nextElement()
    If p.supportsService("com.sun.star.text.Paragraph") Then
      tabs = p.ParaTabStops
      i = Achar(tabs, de)
      If i >= 0 Then
        Cursor(p).ParaTabStops = Refazer(tabs, de, para, True, tabs(i).Alignment, tabs(i).FillChar)
      End If
    End If
  Loop
  gestor.leaveUndoContext()
End Sub

REM O Tab, o Shift+Tab e o Backspace no começo do parágrafo (D-102). O passo
REM é a distância das tabulações padrão do documento.
REM
REM A macro sozinha só espera UMA tecla da fila do motor (a sonda m5-fila: com
REM duas teclas antes, a última chegava depois dela). Por isso ela começa
REM esvaziando a fila (processEventsToIdle): aí o texto e as teclas mandados
REM antes dela já foram processados, e o cursor da vista é o de verdade.
Sub Esperar()
  createUnoService("com.sun.star.awt.Toolkit").processEventsToIdle()
End Sub

Function Passo() As Long
  Dim d As Long
  On Error Goto Padrao
  d = ThisComponent.createInstance("com.sun.star.text.Defaults").ParaTabStopDefaultDistance
  If d > 0 Then
    Passo = d
    Exit Function
  End If
Padrao:
  Passo = 1250
End Function

REM O cursor de texto no começo do parágrafo, se o cursor da vista está sem
REM seleção, no corpo do texto e no começo de um parágrafo com texto; senão Null.
REM (Variant: um Null não cabe numa variável Object, e a macro para em silêncio.)
Function ParagrafoDoRecuo() As Variant
  Dim doc As Object, vc As Object, c As Object
  doc = ThisComponent
  vc = doc.getCurrentController().getViewCursor()
  ParagrafoDoRecuo = Null
  If Not vc.isCollapsed() Then Exit Function
  If Not EqualUnoObjects(vc.getText(), doc.getText()) Then Exit Function
  c = vc.getText().createTextCursorByRange(vc.getStart())
  If Not c.isStartOfParagraph() Then Exit Function
  If c.isEndOfParagraph() Then Exit Function
  ParagrafoDoRecuo = c
End Function

REM O recuo do estilo do parágrafo.
Function DoEstilo(c As Object, nome As String) As Long
  DoEstilo = ThisComponent.getStyleFamilies().getByName("ParagraphStyles").getByName(c.ParaStyleName).getPropertyValue(nome)
End Function

REM Feito à mão: diferente (mais de 0,5 mm) do que o estilo dá. O getPropertyState não serve (a
REM sonda m5-tab: ele diz DEFAULT_VALUE para um recuo posto direto), e um valor
REM direto igual ao do estilo (um DOCX importado) conta como do estilo.
Function AMao(c As Object, nome As String) As Boolean
  AMao = (Abs(c.getPropertyValue(nome) - DoEstilo(c, nome)) > 50)
End Function

REM Volta o recuo ao do estilo, ou um passo para ele.
Sub Abaixar(c As Object, nome As String, passo As Long)
  Dim estilo As Long, novo As Long
  estilo = DoEstilo(c, nome)
  novo = c.getPropertyValue(nome) - passo
  REM Os valores passam por twips e voltam com 1/100 mm a mais ou a menos: a
  REM folga de 0,5 mm evita um recuo de 0,02 mm que sobra do estilo.
  If novo <= estilo + 50 Then
    c.setPropertyToDefault(nome)
  Else
    c.setPropertyValue(nome, novo)
  End If
End Sub

Sub InserirTab()
  Dim vc As Object
  vc = ThisComponent.getCurrentController().getViewCursor()
  vc.getText().insertString(vc, Chr(9), False)
End Sub

Sub Voltar()
  createUnoService("com.sun.star.frame.DispatchHelper").executeDispatch(ThisComponent.getCurrentController().getFrame(), ".uno:SwBackspace", "", 0, Array())
End Sub

Sub RecuoNoTab(volta As Integer)
  Dim c As Variant, gestor As Object, p As Long
  Esperar()
  c = ParagrafoDoRecuo()
  If IsNull(c) Then
    If volta = 0 Then InserirTab()
    Exit Sub
  End If
  p = Passo()
  gestor = ThisComponent.getUndoManager()
  gestor.enterUndoContext("RecuoNoTab")
  If volta = 0 Then
    If c.ParaFirstLineIndent < p - 50 Then
      c.ParaFirstLineIndent = p
    Else
      c.ParaLeftMargin = c.ParaLeftMargin + p
    End If
  ElseIf AMao(c, "ParaLeftMargin") And c.ParaLeftMargin > DoEstilo(c, "ParaLeftMargin") Then
    Abaixar(c, "ParaLeftMargin", p)
  ElseIf AMao(c, "ParaFirstLineIndent") And c.ParaFirstLineIndent > DoEstilo(c, "ParaFirstLineIndent") Then
    Abaixar(c, "ParaFirstLineIndent", p)
  End If
  gestor.leaveUndoContext()
End Sub

Sub RecuoNoBackspace()
  Dim c As Variant, gestor As Object
  Esperar()
  c = ParagrafoDoRecuo()
  If Not IsNull(c) Then
    If AMao(c, "ParaLeftMargin") And c.ParaLeftMargin > DoEstilo(c, "ParaLeftMargin") Then
      gestor = ThisComponent.getUndoManager()
      gestor.enterUndoContext("RecuoNoBackspace")
      Abaixar(c, "ParaLeftMargin", Passo())
      gestor.leaveUndoContext()
      Exit Sub
    ElseIf AMao(c, "ParaFirstLineIndent") Then
      gestor = ThisComponent.getUndoManager()
      gestor.enterUndoContext("RecuoNoBackspace")
      c.setPropertyToDefault("ParaFirstLineIndent")
      gestor.leaveUndoContext()
      Exit Sub
    End If
  End If
  Voltar()
End Sub

REM Os parágrafos que vieram do telefone (D-133), num documento oculto. O
REM arquivo tem uma troca por linha, só em ASCII:
REM   T;índice;estilo;trechos   troca o texto (estilo vazio: o que está)
REM   I;índice;estilo;trechos   põe um depois do índice (-1: no começo)
REM   D;índice                  tira
REM Um trecho é "f:hexa": f é 1 para negrito, 2 para itálico, 3 para os dois.
REM Os índices são os de antes de qualquer troca.
REM Os comentários respondidos, resolvidos e reabertos no telefone (D-142).
REM Cada linha: acao;autor;data;texto;resposta;hora. O comentário se acha pelo
REM autor, a data e o texto, e a resposta entra depois da última da conversa.
Sub Comentarios(autor As String, trocas As String)
  Dim linhas As Variant, v As Variant, k As Long, a As Object, grava As Boolean
  On Error GoTo Fim
  grava = ThisComponent.RecordChanges
  ThisComponent.RecordChanges = False
  linhas = Split(trocas, "|")
  For k = 0 To UBound(linhas)
    v = Split(linhas(k), ";")
    a = AcharComentario(De(v(1)), CStr(v(2)), De(v(3)))
    If Not IsNull(a) Then
      If v(0) = "R" Then
        Responder(a, De(autor), De(v(4)), CStr(v(5)))
      ElseIf v(0) = "E" Then
        a.Content = De(v(4))
      ElseIf v(0) = "X" Then
        ApagarConversa(a)
      Else
        a.Resolved = (v(0) = "S")
      End If
    End If
  Next k
Fim:
  ThisComponent.RecordChanges = grava
End Sub

REM O comentário e as respostas dele, de baixo para cima.
Sub ApagarConversa(a As Object)
  Dim e As Object, f As Object, achou As Boolean, nome As String
  nome = a.Name
  Do While nome <> ""
    achou = False
    e = ThisComponent.getTextFields().createEnumeration()
    Do While e.hasMoreElements() And Not achou
      f = e.nextElement()
      If f.supportsService("com.sun.star.text.textfield.Annotation") Then
        If f.ParentName = nome Then achou = True
      End If
    Loop
    If Not achou Then Exit Do
    ApagarConversa(f)
  Loop
  a.getAnchor().getText().removeTextContent(a)
End Sub

Function Selo(d As Object) As String
  Selo = Format(d.Year, "0000") & Format(d.Month, "00") & Format(d.Day, "00") & _
    Format(d.Hours, "00") & Format(d.Minutes, "00") & Format(d.Seconds, "00")
End Function

REM Sem o texto igual (a formatação do comentário muda a leitura), vale o do
REM mesmo autor na mesma hora, se é um só.
Function AcharComentario(autor As String, data As String, texto As String) As Object
  Dim e As Object, f As Object, quase As Object, n As Long
  e = ThisComponent.getTextFields().createEnumeration()
  Do While e.hasMoreElements()
    f = e.nextElement()
    If f.supportsService("com.sun.star.text.textfield.Annotation") Then
      If f.Author = autor And Selo(f.DateTimeValue) = data Then
        If f.Content = texto Then
          AcharComentario = f
          Exit Function
        End If
        quase = f
        n = n + 1
      End If
    End If
  Loop
  If n = 1 Then AcharComentario = quase
End Function

Function DaHora(hora As String) As Object
  Dim d As New com.sun.star.util.DateTime
  d.Year = CInt(Mid(hora, 1, 4))
  d.Month = CInt(Mid(hora, 5, 2))
  d.Day = CInt(Mid(hora, 7, 2))
  d.Hours = CInt(Mid(hora, 9, 2))
  d.Minutes = CInt(Mid(hora, 11, 2))
  d.Seconds = CInt(Mid(hora, 13, 2))
  DaHora = d
End Function

Sub Responder(a As Object, autor As String, texto As String, hora As String)
  Dim e As Object, f As Object, r As Object, onde As Object, t As Object
  REM Um comentário sem trecho pode não ter nome, e a resposta aponta para ele.
  If a.Name = "" Then a.Name = "__Quill__" & hora
  t = a.getAnchor().getText()
  onde = a.getAnchor().getEnd()
  e = ThisComponent.getTextFields().createEnumeration()
  Do While e.hasMoreElements()
    f = e.nextElement()
    If f.supportsService("com.sun.star.text.textfield.Annotation") Then
      If f.ParentName = a.Name Then
        If t.compareRegionEnds(onde, f.getAnchor()) = 1 Then onde = f.getAnchor().getEnd()
      End If
    End If
  Loop
  r = ThisComponent.createInstance("com.sun.star.text.textfield.Annotation")
  r.Author = autor
  r.Content = texto
  r.DateTimeValue = DaHora(hora)
  r.ParentName = a.Name
  t.insertTextContent(onde, r, False)
End Sub

Sub AplicarParagrafos(trocas As String)
  Dim txt As Object, e As Object, ps() As Object, n As Long, k As Long
  Dim linhas As Variant, v As Variant, i As Long, x As Object
  REM Um erro sem dono abriria uma janela que ninguém vê, e o motor pararia:
  REM a macro só acaba, e o Quill confere o resultado.
  On Error GoTo Fim
  txt = ThisComponent.getText()
  REM Conta antes: com um ReDim Preserve no laço, o Basic não anda na lista.
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    x = e.nextElement()
    n = n + 1
  Loop
  ReDim ps(n)
  n = 0
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    ps(n) = e.nextElement()
    n = n + 1
  Loop
  GarantirCena(trocas, "00430065006e0061")
  linhas = Split(trocas, "|")
  For k = 0 To UBound(linhas)
    v = Split(linhas(k), ";")
    i = CLng(v(1))
    If v(0) = "T" Then
      TrocarParagrafo(txt, ps(i), v)
    ElseIf v(0) = "I" Then
      PorNoIndice(txt, ps, i, n, v)
    ElseIf v(0) = "D" Then
      TirarParagrafo(txt, ps, i)
    End If
  Next k
Fim:
End Sub

REM As sugestões da IA (D-157), num documento oculto: tudo entra pela Revisão,
REM e o resto do parágrafo não é tocado. Os índices são os do motor, de antes
REM de qualquer troca, e as linhas vêm de trás para a frente:
REM   E;índice;início;tamanhos;trechos  troca um pedaço do parágrafo; entre
REM                                    dois tamanhos há um comentário, que fica
REM   F;índice;início;tamanho;marcas    firma as marcas do que vai sair
REM   D;índice;até;lado                 tira: a quebra de cima ("c"), a de
REM                                    baixo ("b") ou as duas, com uma posta ("d")
REM   I;índice;estilo;trechos           põe um depois (-1: no começo)
REM   M;motivo                         o das linhas seguintes (D-158)
REM   S;arquivo                        traz os estilos que faltam aqui
REM Os novos do mesmo índice vêm em ordem, cada um depois do anterior.
Sub Sugerir(trocas As String)
  Dim motivo As String
  Dim txt As Object, e As Object, ps() As Object, n As Long, k As Long
  Dim linhas As Variant, v As Variant, i As Long, x As Object, grava As Boolean
  Dim c As Object, d As Object, posto As Long
  On Error GoTo Fim
  txt = ThisComponent.getText()
  grava = ThisComponent.RecordChanges
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    x = e.nextElement()
    n = n + 1
  Loop
  ReDim ps(n)
  n = 0
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    ps(n) = e.nextElement()
    n = n + 1
  Loop
  posto = -2
  ThisComponent.RecordChanges = True
  linhas = Split(trocas, "|")
  For k = 0 To UBound(linhas)
    v = Split(linhas(k), ";")
    If v(0) <> "M" And v(0) <> "S" Then i = CLng(v(1))
    If v(0) = "M" Then
      motivo = De(v(1))
    ElseIf v(0) = "S" Then
      TrazerEstilos(De(v(1)))
    ElseIf v(0) = "E" Then
      SugerirTroca(txt, ps(i), v, motivo)
    ElseIf v(0) = "D" Then
      SugerirTirar(txt, ps, v, motivo)
    ElseIf v(0) = "F" Then
      SugerirFirmar(txt, ps(i), v)
    ElseIf v(0) = "I" Then
      If i = posto Then
        c.gotoEndOfParagraph(False)
        txt.insertControlCharacter(c, 0, False)
      ElseIf i < 0 Then
        c = txt.createTextCursor()
        c.gotoStart(False)
        txt.insertControlCharacter(c, 0, False)
        c.goLeft(1, False)
      Else
        c = txt.createTextCursorByRange(ps(i).getStart())
        c.gotoEndOfParagraph(False)
        txt.insertControlCharacter(c, 0, False)
        REM Dividir deixa o objeto na metade de baixo: o de cima se acha de novo.
        d = txt.createTextCursorByRange(c.getStart())
        d.goLeft(1, False)
        ps(i) = d.createEnumeration().nextElement()
      End If
      posto = i
      REM A cara do novo não é outra sugestão: vai com ele.
      ThisComponent.RecordChanges = False
      c.NumberingStyleName = ""
      If c.ParaStyleName <> De(v(2)) Then c.ParaStyleName = De(v(2))
      c.setPropertyToDefault("CharWeight")
      c.setPropertyToDefault("CharPosture")
      c.setPropertyToDefault("CharUnderline")
      c.setPropertyToDefault("CharStrikeout")
      SugerirTrechos(txt, c, v, 3)
      d = txt.createTextCursorByRange(c)
      d.gotoStartOfParagraph(False)
      d.gotoEndOfParagraph(True)
      Porque(d, motivo)
    End If
  Next k
Fim:
  ThisComponent.RecordChanges = grava
End Sub

REM O novo entra depois do que sai, como no Word, e com a cara dele.
Sub SugerirTroca(txt As Object, p As Object, v As Variant, motivo As String)
  Dim c As Object, d As Object, k As Integer, quanto As Long, t As Variant, em1 As Long
  t = Split(v(3), ":")
  quanto = UBound(t)
  For k = 0 To UBound(t)
    quanto = quanto + CLng(t(k))
  Next k
  c = txt.createTextCursorByRange(p.getStart())
  Andar(c, CLng(v(2)) + quanto, False)
  SugerirTrechos(txt, c, v, 4)
  em1 = CLng(v(2)) + quanto
  For k = UBound(t) To 0 Step -1
    em1 = em1 - CLng(t(k))
    If CLng(t(k)) > 0 Then
      d = txt.createTextCursorByRange(p.getStart())
      Andar(d, em1, False)
      Andar(d, CLng(t(k)), True)
      d.setString("")
    End If
    em1 = em1 - 1
  Next k
  If motivo = "" Then Exit Sub
  For k = 4 To UBound(v)
    quanto = quanto + (Len(v(k)) - 3) / 4
  Next k
  d = txt.createTextCursorByRange(p.getStart())
  Andar(d, CLng(v(2)), False)
  Andar(d, quanto, True)
  Porque(d, motivo)
End Sub

REM O motivo fica nas alterações do trecho c. O motor só o aceita da vista.
Sub Porque(c As Object, motivo As String)
  Dim p(0) As New com.sun.star.beans.PropertyValue
  If motivo = "" Then Exit Sub
  ThisComponent.getCurrentController().select(c)
  p(0).Name = "Text"
  p(0).Value = motivo
  CreateUnoService("com.sun.star.frame.DispatchHelper").executeDispatch( _
    ThisComponent.getCurrentController().getFrame(), ".uno:CommentChangeTracking", "", 0, p())
End Sub

REM Os estilos de parágrafo que este documento não tem, do arquivo de outro
REM capítulo. Os que ele tem ficam como estão. O LoadTextStyles é também o
REM dos parágrafos.
Sub TrazerEstilos(arquivo As String)
  Dim o(5) As New com.sun.star.beans.PropertyValue, i As Integer
  o(0).Name = "OverwriteStyles"
  o(1).Name = "LoadTextStyles"
  o(2).Name = "LoadFrameStyles"
  o(3).Name = "LoadPageStyles"
  o(4).Name = "LoadNumberingStyles"
  o(5).Name = "LoadTableStyles"
  For i = 0 To 5
    o(i).Value = (i = 1)
  Next i
  ThisComponent.getStyleFamilies().loadStylesFromURL(arquivo, o())
End Sub

REM Um parágrafo vazio no começo e dois no fim. Ao entrar em outro arquivo (a
REM 24.2), um comentário do primeiro parágrafo se estica até o fim, e o último
REM perde a formatação: o Quill os põe numa cópia, antes do JuntarArquivo.
Sub PorVazios()
  Dim txt As Object, c As Object, p As Object, i As Integer
  On Error GoTo Fim
  txt = ThisComponent.getText()
  p = txt.createEnumeration().nextElement()
  If EhTabela(p) Then
    txt.insertTextContentBefore(ThisComponent.createInstance("com.sun.star.text.Paragraph"), p)
  Else
    c = txt.createTextCursorByRange(p.getStart())
    txt.insertControlCharacter(c, com.sun.star.text.ControlCharacter.PARAGRAPH_BREAK, False)
  End If
  c = txt.createTextCursor()
  c.gotoStart(False)
  c.ParaStyleName = "Standard"
  c.setAllPropertiesToDefault()
  For i = 1 To 2
    c.gotoEnd(False)
    txt.insertControlCharacter(c, com.sun.star.text.ControlCharacter.PARAGRAPH_BREAK, False)
  Next i
Fim:
End Sub

REM Põe outro arquivo, já com os vazios do PorVazios, no fim deste documento: é
REM como dois capítulos fechados se juntam (D-165). O Quill confere depois.
Sub JuntarArquivo(arquivo As String)
  Dim txt As Object, c As Object, e As Object, n As Long, i As Long
  On Error GoTo Fim
  txt = ThisComponent.getText()
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    e.nextElement()
    n = n + 1
  Loop
  c = txt.createTextCursor()
  c.gotoEnd(False)
  txt.insertControlCharacter(c, com.sun.star.text.ControlCharacter.PARAGRAPH_BREAK, False)
  c.gotoEnd(False)
  REM O itálico e a lista do fim deste não entram no começo do outro.
  c.ParaStyleName = "Standard"
  c.setAllPropertiesToDefault()
  c.setPropertyToDefault("NumberingRules")
  c.insertDocumentFromURL(De(arquivo), Array())
  c.gotoEnd(False)
  c.goLeft(2, True)
  c.setString("")
  REM O vazio do começo, entre os dois textos.
  e = txt.createEnumeration()
  For i = 1 To n
    e.nextElement()
  Next i
  e.nextElement().dispose()
Fim:
End Sub

REM Rejeita a alteração de um número, na ordem do texto. O comando só vale com
REM ela selecionada, e num documento que não abriu só para leitura.
Sub Desfazer(numero As Long)
  Decidir(numero, ".uno:RejectTrackedChange")
End Sub

REM Devolve o trecho dela, que fica no texto depois de aceita.
Function Decidir(numero As Long, comando As String) As Object
  Dim p() As New com.sun.star.beans.PropertyValue
  Dim e As Object, x As Object, c As Object, n As Long
  e = ThisComponent.getRedlines().createEnumeration()
  For n = 0 To numero
    If Not e.hasMoreElements() Then Exit Function
    x = e.nextElement()
  Next n
  c = x.RedlineStart.getText().createTextCursorByRange(x.RedlineStart)
  c.gotoRange(x.RedlineEnd, True)
  ThisComponent.getCurrentController().select(c)
  CreateUnoService("com.sun.star.frame.DispatchHelper").executeDispatch( _
    ThisComponent.getCurrentController().getFrame(), comando, "", 0, p())
  Decidir = c
End Function

REM O que se decidiu no telefone (D-161), do maior número para o menor:
REM   A;número          aceita
REM   R;número          rejeita
REM   E;número;texto    aceita, e o que entrou passa a ser este texto
Sub Revisar(decisoes As String)
  Dim linhas As Variant, v As Variant, k As Long, c As Object, grava As Boolean
  On Error GoTo Fim
  grava = ThisComponent.RecordChanges
  linhas = Split(decisoes, "|")
  For k = 0 To UBound(linhas)
    v = Split(linhas(k), ";")
    If v(0) = "R" Then
      Desfazer(CLng(v(1)))
    Else
      c = Decidir(CLng(v(1)), ".uno:AcceptTrackedChange")
      If v(0) = "E" Then
        ThisComponent.RecordChanges = False
        PorNoLugar(c, De(v(2)))
        ThisComponent.RecordChanges = grava
      End If
    End If
  Next k
Fim:
  ThisComponent.RecordChanges = grava
End Sub

REM Só o meio que muda, para o resto ficar com a formatação dele. As quebras de
REM parágrafo das pontas não são do texto.
Sub PorNoLugar(c As Object, novo As String)
  Dim era As String, a As Long, i As Long, z As Long, d As Object
  era = c.getString()
  Do While Left(era, 1) = Chr(10) Or Left(era, 1) = Chr(13)
    If Left(era, 2) = Chr(13) & Chr(10) Then era = Mid(era, 2)
    era = Mid(era, 2)
    a = a + 1
  Loop
  Do While Right(era, 1) = Chr(10) Or Right(era, 1) = Chr(13)
    era = Left(era, Len(era) - 1)
  Loop
  Do While i < Len(era) And i < Len(novo) And StrComp(Mid(era, i + 1, 1), Mid(novo, i + 1, 1), 1) = 0
    i = i + 1
  Loop
  Do While z < Len(era) - i And z < Len(novo) - i And StrComp(Mid(era, Len(era) - z, 1), Mid(novo, Len(novo) - z, 1), 1) = 0
    z = z + 1
  Loop
  d = c.getText().createTextCursorByRange(c.getStart())
  Andar(d, a + i, False)
  Andar(d, Len(era) - i - z, True)
  d.setString(Mid(novo, i + 1, Len(novo) - i - z))
End Sub

REM Retira sugestões e comentários que ainda esperam (D-159). As sugestões, pelo
REM número na lista do motor, do maior para o menor; os comentários, pelo
REM autor;hora;texto de cada um.
Sub Retirar(numeros As String, comentarios1 As String)
  Dim v As Variant, w As Variant, k As Long, a As Object
  On Error GoTo Fim
  If comentarios1 <> "" Then
    v = Split(comentarios1, "|")
    For k = 0 To UBound(v)
      w = Split(v(k), ";")
      a = AcharComentario(De(w(0)), CStr(w(1)), De(w(2)))
      If Not IsNull(a) Then a.getAnchor().getText().removeTextContent(a)
    Next k
  End If
  If numeros = "" Then Exit Sub
  v = Split(numeros, ":")
  For k = 0 To UBound(v)
    Desfazer(CLng(v(k)))
  Next k
Fim:
End Sub

REM Os comentários da IA (D-158), de trás para a frente. Sem tamanho, o do
REM parágrafo inteiro:
REM   índice;início;tamanho;texto
REM Um do telefone (D-161) traz também a hora em que se escreveu.
Sub Comentar(autor As String, linhas1 As String)
  Dim txt As Object, e As Object, ps() As Object, n As Long, k As Long
  Dim linhas As Variant, v As Variant, c As Object, f As Object, grava As Boolean
  Dim q As New com.sun.star.util.DateTime
  On Error GoTo Fim
  txt = ThisComponent.getText()
  grava = ThisComponent.RecordChanges
  ThisComponent.RecordChanges = False
  q.Year = Year(Now())
  q.Month = Month(Now())
  q.Day = Day(Now())
  q.Hours = Hour(Now())
  q.Minutes = Minute(Now())
  q.Seconds = Second(Now())
  e = txt.createEnumeration()
  Do While e.hasMoreElements()
    ReDim Preserve ps(n)
    ps(n) = e.nextElement()
    n = n + 1
  Loop
  linhas = Split(linhas1, "|")
  For k = 0 To UBound(linhas)
    v = Split(linhas(k), ";")
    c = txt.createTextCursorByRange(ps(CLng(v(0))).getStart())
    If CLng(v(2)) = 0 Then
      c.gotoEndOfParagraph(True)
    Else
      Andar(c, CLng(v(1)), False)
      Andar(c, CLng(v(2)), True)
    End If
    f = ThisComponent.createInstance("com.sun.star.text.textfield.Annotation")
    f.Author = De(autor)
    f.Content = De(v(3))
    f.DateTimeValue = q
    If UBound(v) >= 4 Then f.DateTimeValue = DaHora(CStr(v(4)))
    txt.insertTextContent(c, f, True)
  Next k
Fim:
  ThisComponent.RecordChanges = grava
End Sub

REM O goRight só vai até 32767.
Sub Andar(c As Object, quanto As Long, marca As Boolean)
  Dim falta As Long
  falta = quanto
  Do While falta > 30000
    c.goRight(30000, marca)
    falta = falta - 30000
  Loop
  If falta > 0 Then c.goRight(falta, marca)
End Sub

REM Cada trecho: que marcas mudam em relação ao texto de antes dele, como
REM ficam, dois-pontos e o texto. Só o texto fica na Revisão.
Sub SugerirTrechos(txt As Object, c As Object, v As Variant, de1 As Integer)
  Dim i As Integer, m As Integer, f As Integer
  For i = de1 To UBound(v)
    m = InStr("0123456789abcdef", Left(v(i), 1)) - 1
    f = InStr("0123456789abcdef", Mid(v(i), 2, 1)) - 1
    c.collapseToEnd()
    ThisComponent.RecordChanges = True
    txt.insertString(c, De(Mid(v(i), 4)), True)
    ThisComponent.RecordChanges = False
    If m And 1 Then c.CharWeight = IIf(f And 1, 150, 100)
    If m And 2 Then c.CharPosture = IIf(f And 2, 2, 0)
    If m And 4 Then c.CharUnderline = IIf(f And 4, 1, 0)
    If m And 8 Then c.CharStrikeout = IIf(f And 8, 1, 0)
  Next i
  ThisComponent.RecordChanges = True
End Sub

REM Os parágrafos de v(1) a v(2), com a quebra de cima ("c") ou a de baixo: a
REM do lado que tem a mesma cara deles, porque o ODT só guarda uma das duas.
Sub SugerirTirar(txt As Object, ps As Variant, v As Variant, motivo As String)
  Dim c As Object, d As Object, r As Object
  c = txt.createTextCursorByRange(ps(CLng(v(1))).getStart())
  If v(3) = "d" Then
    c = txt.createTextCursorByRange(ps(CLng(v(1)) - 1).getStart())
    c.gotoEndOfParagraph(False)
    txt.insertControlCharacter(c, 0, False)
    r = txt.createTextCursorByRange(c.getStart())
    r.goLeft(1, False)
    ps(CLng(v(1)) - 1) = r.createEnumeration().nextElement()
    c = txt.createTextCursorByRange(c.getStart())
    d = txt.createTextCursorByRange(ps(CLng(v(2)) + 1).getStart())
    r.gotoRange(d, True)
    c.gotoRange(d, True)
    c.setString("")
    Porque(r, motivo)
    Exit Sub
  End If
  If v(3) = "c" Then
    c.goLeft(1, False)
    d = txt.createTextCursorByRange(ps(CLng(v(2))).getStart())
    d.gotoEndOfParagraph(False)
  Else
    d = txt.createTextCursorByRange(ps(CLng(v(2)) + 1).getStart())
  End If
  c.gotoRange(d, True)
  r = txt.createTextCursorByRange(c)
  c.setString("")
  Porque(r, motivo)
End Sub

REM O que vai sair de um parágrafo que fica todo em itálico diz que não é
REM itálico: senão, no ODT, ele pega a marca do parágrafo.
Sub SugerirFirmar(txt As Object, p As Object, v As Variant)
  Dim c As Object, m As Integer
  c = txt.createTextCursorByRange(p.getStart())
  Andar(c, CLng(v(2)), False)
  Andar(c, CLng(v(3)), True)
  m = InStr("0123456789abcdef", v(4)) - 1
  ThisComponent.RecordChanges = False
  If m And 1 Then
    If c.CharWeight <= 100 Then c.CharWeight = 100
  End If
  If m And 2 Then
    If c.CharPosture = 0 Then c.CharPosture = 0
  End If
  If m And 4 Then
    If c.CharUnderline = 0 Then c.CharUnderline = 0
  End If
  If m And 8 Then
    If c.CharStrikeout = 0 Then c.CharStrikeout = 0
  End If
  ThisComponent.RecordChanges = True
End Sub

REM Junta com o de cima, que fica como está. O dispose() do parágrafo leva
REM junto a nota de rodapé do de baixo (a 24.2).
Sub TirarParagrafo(txt As Object, ps As Variant, i As Long)
  Dim c As Object, sobe As Boolean
  REM Uma tabela só sai quando o capítulo se divide (D-147).
  If EhTabela(ps(i)) Then
    ps(i).dispose()
    If i + 1 < UBound(ps) Then ps(i) = ps(i + 1)
    Exit Sub
  End If
  c = txt.createTextCursorByRange(ps(i).getStart())
  If i > 0 Then sobe = Not (EhTabela(ps(i - 1)) Or NaSecao(ps(i - 1)))
  REM O itálico do que sai não fica no fim do de cima.
  ps(i).setPropertyToDefault("CharWeight")
  ps(i).setPropertyToDefault("CharPosture")
  ps(i).setPropertyToDefault("CharUnderline")
  ps(i).setPropertyToDefault("CharStrikeout")
  If sobe Then
    c.goLeft(1, False)
    c.goRight(1, True)
    c.gotoEndOfParagraph(True)
  Else
    c.gotoEndOfParagraph(True)
    c.goRight(1, True)
  End If
  c.setString("")
  REM Quem procura o de baixo acha o que ficou no lugar.
  If i + 1 < UBound(ps) Then ps(i) = ps(i + 1)
End Sub

Sub TrocarParagrafo(txt As Object, p As Object, v As Variant)
  Dim c As Object
  If v(2) <> "" Then p.ParaStyleName = De(v(2))
  c = txt.createTextCursorByRange(p.getStart())
  c.gotoEndOfParagraph(True)
  c.setString("")
  REM O negrito do parágrafo inteiro mora no parágrafo, e não no texto.
  p.setPropertyToDefault("CharWeight")
  p.setPropertyToDefault("CharPosture")
  p.setPropertyToDefault("CharUnderline")
  p.setPropertyToDefault("CharStrikeout")
  PorTrechos(txt, c, v)
End Sub

REM Depois de uma tabela ou de uma seção (um sumário, colunas), o texto novo
REM entra antes do parágrafo de baixo, para não cair dentro dela.
Sub PorNoIndice(txt As Object, ps As Variant, i As Long, n As Long, v As Variant)
  Dim baixo As Boolean
  If i < 0 Then
    ps(0) = PorParagrafo(txt, ps(0), v, True)
    Exit Sub
  End If
  If i + 1 < n Then
    If NaSecao(ps(i)) Then baixo = Not NaSecao(ps(i + 1))
    If EhTabela(ps(i)) Then baixo = Not EhTabela(ps(i + 1))
  End If
  If baixo Then
    ps(i + 1) = PorParagrafo(txt, ps(i + 1), v, True)
  Else
    ps(i) = PorParagrafo(txt, ps(i), v, False)
  End If
End Sub

Function EhTabela(p As Object) As Boolean
  EhTabela = p.supportsService("com.sun.star.text.TextTable")
End Function

Function NaSecao(p As Object) As Boolean
  Dim d As Variant
  d = p.TextSection
  NaSecao = Not (IsNull(d) Or IsEmpty(d))
End Function

REM Põe um parágrafo antes ou depois de p e devolve o que o próximo usa: o
REM novo (antes) ou o p (depois). Dividir um parágrafo deixa o objeto dele na
REM metade de baixo, então o p é achado de novo.
Function PorParagrafo(txt As Object, p As Object, v As Variant, antes As Boolean) As Object
  Dim c As Object, d As Object, igual As Boolean
  If EhTabela(p) Then
    REM Só o texto novo antes da tabela que abre o documento.
    d = ThisComponent.createInstance("com.sun.star.text.Paragraph")
    txt.insertTextContentBefore(d, p)
    c = txt.createTextCursor()
    c.gotoStart(False)
  ElseIf antes Then
    c = txt.createTextCursorByRange(p.getStart())
    txt.insertControlCharacter(c, com.sun.star.text.ControlCharacter.PARAGRAPH_BREAK, False)
    c.goLeft(1, False)
  Else
    c = txt.createTextCursorByRange(p.getEnd())
    txt.insertControlCharacter(c, com.sun.star.text.ControlCharacter.PARAGRAPH_BREAK, False)
    d = txt.createTextCursorByRange(c.getStart())
    d.goLeft(1, False)
    PorParagrafo = d.createEnumeration().nextElement()
    REM Depois de um do mesmo estilo, o novo fica com a formatação dele (D-146),
    REM como no Enter. Dar o estilo de novo a tiraria. Pergunta-se ao novo: no
    REM fim de um título, a quebra já dá o estilo seguinte.
    igual = (c.ParaStyleName = De(v(2)))
  End If
  c.NumberingStyleName = ""
  If Not igual Then c.ParaStyleName = De(v(2))
  c.setPropertyToDefault("CharWeight")
  c.setPropertyToDefault("CharPosture")
  c.setPropertyToDefault("CharUnderline")
  c.setPropertyToDefault("CharStrikeout")
  PorTrechos(txt, c, v)
  If antes Then PorParagrafo = c.createEnumeration().nextElement()
End Function

REM O alinhamento (v(3)): vazio fica, "e" é o do estilo. Depois, os trechos: as
REM marcas num dígito hexadecimal, dois-pontos e o texto.
Sub PorTrechos(txt As Object, c As Object, v As Variant)
  Dim i As Integer, f As Integer
  If v(3) = "e" Then
    c.setPropertyToDefault("ParaAdjust")
  ElseIf v(3) <> "" Then
    c.ParaAdjust = CInt(v(3))
  End If
  For i = 4 To UBound(v)
    f = InStr("0123456789abcdef", Left(v(i), 1)) - 1
    c.collapseToEnd()
    txt.insertString(c, De(Mid(v(i), 3)), True)
    If f And 1 Then c.CharWeight = 150 Else c.setPropertyToDefault("CharWeight")
    If f And 2 Then c.CharPosture = 2 Else c.setPropertyToDefault("CharPosture")
    If f And 4 Then c.CharUnderline = 1 Else c.setPropertyToDefault("CharUnderline")
    If f And 8 Then c.CharStrikeout = 1 Else c.setPropertyToDefault("CharStrikeout")
  Next i
End Sub

REM O estilo da cena, num documento que ainda não o tem (D-147): o mesmo que o
REM Quill põe pela cópia.
Sub GarantirCena(trocas As String, nome As String)
  Dim es As Object, e As Object
  If InStr(trocas, ";" & nome & ";") = 0 Then Exit Sub
  es = ThisComponent.getStyleFamilies().getByName("ParagraphStyles")
  If es.hasByName(De(nome)) Then Exit Sub
  e = ThisComponent.createInstance("com.sun.star.style.ParagraphStyle")
  es.insertByName(De(nome), e)
  e.ParentStyle = "Standard"
  e.ParaAdjust = 3
  e.ParaKeepTogether = True
  e.ParaFirstLineIndent = 0
  e.ParaTopMargin = 423
  e.ParaBottomMargin = 423
End Sub

REM As etiquetas vêm separadas por quebras de linha.
Sub Propriedades(titulo As String, assunto As String, autor As String, etiquetas As String, comentario As String)
  Dim p As Object, k As String, vazio() As String
  p = ThisComponent.getDocumentProperties()
  p.Title = De(titulo)
  p.Subject = De(assunto)
  p.Author = De(autor)
  p.Description = De(comentario)
  k = De(etiquetas)
  If k = "" Then p.Keywords = vazio() Else p.Keywords = Split(k, Chr(10))
  ThisComponent.setModified(True)
End Sub

REM O Layout e o Inserir (D-092). Os números de linha, de 5 em 5 como no
REM Word, ligados ou não.
Sub Linhas(liga As Integer)
  Dim n As Object
  n = ThisComponent.getLineNumberingProperties()
  n.IsOn = (liga = 1)
  n.Interval = 5
  n.CountEmptyLines = False
End Sub

REM A cor do estilo de página do cursor; -1 tira. O .uno:FillPageColor da
REM 24.2 ignora a cor (põe a azul padrão).
Sub CorPagina(cor As Long)
  Dim vc As Object, ps As Object
  vc = ThisComponent.getCurrentController().getViewCursor()
  ps = ThisComponent.getStyleFamilies().getByName("PageStyles").getByName(vc.PageStyleName)
  If cor < 0 Then
    ps.FillStyle = com.sun.star.drawing.FillStyle.NONE
  Else
    ps.FillStyle = com.sun.star.drawing.FillStyle.SOLID
    ps.FillColor = cor
  End If
  ThisComponent.setModified(True)
End Sub

REM Uma caixa de texto no parágrafo do cursor, com a largura em 1/100 mm; o
REM cursor vai para dentro dela.
Sub Caixa(largura As Long)
  Dim vc As Object, f As Object
  Dim sz As New com.sun.star.awt.Size
  vc = ThisComponent.getCurrentController().getViewCursor()
  f = ThisComponent.createInstance("com.sun.star.text.TextFrame")
  sz.Width = largura
  sz.Height = 1000
  f.Size = sz
  f.AnchorType = com.sun.star.text.TextContentAnchorType.AT_PARAGRAPH
  vc.getText().insertTextContent(vc, f, False)
  vc.gotoRange(f.getText().getStart(), False)
End Sub

''';
