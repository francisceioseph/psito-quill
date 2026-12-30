// Um parágrafo na página: o texto de agora, e o que se leu dele.
import 'package:flutter/widgets.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';

class PageItem {
  PageItem(this.origin, this.para, {this.frame, this.blocks = const []})
    : raw = blocks,
      _read = para,
      _born = false,
      touched = false;

  /// Um parágrafo nascido aqui, depois de [above]: do mesmo estilo, tem a cara
  /// dele, como no computador (D-146).
  PageItem.after(PageItem? above, this.para)
    : _read = para,
      _born = true,
      touched = true,
      blocks = const [],
      raw = const [],
      frame = above != null && above.para.style == para.style
          ? above._frameNow
          : null;

  /// Ainda não se leu: não há blocos para mostrar, e o texto é o de [para].
  bool _born;
  TextBlock? get _frameNow => para.style == _read.style ? frame : null;

  /// O texto lido de novo.
  void readAs(PageItem now) {
    origin = now.origin;
    _read = para;
    blocks = now.blocks;
    raw = now.raw;
    frame = now.frame;
    _born = now._born;
  }

  /// O lugar dele na base; null é novo. Muda quando o texto vai ao computador
  /// no meio da escrita.
  int? origin;
  Para para;

  /// O parágrafo como se leu: os blocos que ele mostra, e um vazio com a cara
  /// dele. [frame] é null num nascido aqui.
  Para _read;
  List<TextBlock> blocks;
  TextBlock? frame;

  /// Os blocos como vieram do arquivo, com tudo o que a Revisão marca; os
  /// [blocks] são eles com o que já se decidiu (D-161).
  List<TextBlock> raw;

  /// Entre [from] e [to] do [plain], sem o que a Revisão quer tirar.
  String keptIn(int from, int to) {
    if (!para.locked || blocks.isEmpty) return plain.substring(from, to);
    final out = StringBuffer();
    var at = 0;
    for (final b in blocks) {
      for (final r in b.runs) {
        final a = (from - at).clamp(0, r.text.length);
        final z = (to - at).clamp(0, r.text.length);
        if (!r.gone && r.note == null) out.write(r.text.substring(a, z));
        at += r.text.length;
      }
    }
    return out.toString();
  }

  String get kept => keptIn(0, plain.length);

  /// Mexido ou nascido aqui: vazio, ainda ocupa a linha dele. Um vazio do
  /// arquivo é só um espaço do papel, e não aparece.
  bool touched;
  final key = GlobalKey();

  /// O desenho dele, só enquanto está na página ([ItemBox]). A chave não serve:
  /// no meio de um quadro, ela ainda aponta para o que a lista já soltou.
  RenderBox? box;

  /// Muda com o texto dele: só ele se desenha de novo a cada letra.
  final turn = ValueNotifier(0);

  /// Uma caixa que mora junto dele: tirá-lo a levaria.
  bool get hasBox => blocks.any((b) => b.source < 0);

  /// O texto que se vê: num travado, com os números das notas e as caixas.
  String get plain => !para.locked || blocks.isEmpty
      ? para.text
      : [
          for (final b in blocks)
            for (final r in b.runs) r.text,
        ].join();

  TextBlock look(Map<String, TextLook> styles) {
    final f = _frameNow, style = styles[para.style];
    return alignedAs(
      (f != null && _born ? heirOf(f, style) : f) ??
          blockOfStyle(para.style, style),
      para,
      style,
    );
  }

  /// O parágrafo no estilo [style]. Trocar de estilo tira o alinhamento posto,
  /// como no computador; voltar ao que se leu o traz de volta.
  Para styled(String style) => Para(
    style,
    para.runs,
    align: style == para.style
        ? para.align
        : style == _read.style
        ? _read.align
        : ParaAlign.style,
  );

  List<TextBlock> shown(Map<String, TextLook> styles) {
    if (para == _read && !_born) return blocks;
    final l = look(styles);
    return [
      if (para.text.trim().isNotEmpty || touched && para.text.isNotEmpty)
        l.withRuns(runsOf(para, l.look)),
      // As caixas que estavam junto dele.
      for (final b in blocks)
        if (b.source < 0) b,
    ];
  }
}
