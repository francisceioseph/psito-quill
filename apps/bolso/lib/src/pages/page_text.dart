// O que a página lê: qual documento, e o texto dele por parágrafo, com o que se
// escreveu aqui por cima.
import 'dart:isolate';

import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/chapter_text.dart';
import 'package:psito_quill_book/comments.dart';
import 'package:psito_quill_book/merge.dart' show alignParas;
import 'package:psito_quill_book/odt_zip.dart';
import 'package:psito_quill_book/overlay.dart';
import 'package:psito_quill_book/paragraphs.dart';
import 'package:psito_quill_book/review.dart';
import 'package:psito_quill_book/text_look.dart' show isWritingStyle;

/// O que se lê: o id e o arquivo (relativo à pasta do livro), e a ficha do
/// capítulo, se é um.
class ReadingDoc {
  ReadingDoc.chapter(BookNode this.node)
    : id = node.id,
      note = null,
      _title = null,
      inManuscript = true;
  ReadingDoc.loose(BookNode this.node)
    : id = node.id,
      note = null,
      _title = null,
      inManuscript = false;
  ReadingDoc.note(BookNote this.note)
    : id = note.id,
      node = null,
      _title = null,
      inManuscript = false;

  /// Um rascunho nascido aqui, que a cópia do livro ainda não tem.
  ReadingDoc.fresh(this.id, String title)
    : node = null,
      note = null,
      _title = title,
      inManuscript = false;

  final String id;
  final bool inManuscript;
  final BookNode? node;
  final BookNote? note;

  final String? _title;

  String get title => node?.title ?? note?.name ?? _title!;
  String? get file => node != null ? node!.file : note?.file;
}

/// O que se leu do arquivo, por parágrafo do que vale agora.
class PageText {
  PageText._(
    ChapterText text,
    this.doc,
    List<Para> now, {
    required this.offered,
    this.threads = const [],
    this.suggestions = const [],
    this.changesAt = const {},
    double? bodySize,
  }) : notes = text.notes,
       styles = _withHeadings({for (final s in text.styles) s.name: s.look}),
       bodySize = bodySize ?? text.bodySize {
    final all = blocksByPara(text, doc.paras, now);
    blocks = all.blocks;
    frames = all.frames;
    fonts = {
      ...ChapterText([for (final b in blocks) ...b], notes).fonts,
      for (final f in frames) ?f.look.font,
    };
  }

  /// Lê o arquivo em [path], num isolate, com [now] por cima; null se não se
  /// lê. Sem arquivo é um rascunho nascido aqui, com a cara do capítulo em
  /// [first].
  static Future<PageText?> read(String? path, List<Para>? now, String? first) =>
      Isolate.run(() {
        if (path == null) {
          // Um rascunho nascido aqui: a cara do primeiro capítulo, e só os
          // estilos que todo documento tem.
          final like = first == null ? null : readChapterText(first);
          return PageText._(
            ChapterText(const [], const [], styles: like?.styles ?? const []),
            const ParaDoc([], [], tracked: false),
            now!,
            offered: const [],
            bodySize: like?.bodySize,
          );
        }
        final text = readChapterText(path, review: true);
        final doc = readParagraphs(path);
        if (text == null || doc == null) return null;
        // Onde cada parágrafo do arquivo está no texto de agora.
        final threads = readThreads(path) ?? const [];
        final xml = doc.tracked ? readOdtContent(path) : null;
        final suggestions = xml == null
            ? const <BookSuggestion>[]
            : suggestionsOn(xml);
        final spot = now == null || threads.isEmpty && suggestions.isEmpty
            ? null
            : alignParas(doc.paras, now);
        return PageText._(
          text,
          // As assinaturas são da conferência, no computador.
          ParaDoc(doc.paras, const [], tracked: doc.tracked),
          now ?? doc.paras,
          threads: [
            for (final t in threads)
              t.para < 0 || spot == null ? t : t.copyWith(para: spot[t.para]),
          ],
          suggestions: suggestions,
          changesAt: {
            for (final MapEntry(:key, :value) in text.changesAt.entries)
              key: spot == null || value < 0 || value >= spot.length
                  ? value
                  : spot[value],
          },
          offered: [
            for (final s in text.styles)
              if (isWritingStyle(s.name)) s.name,
          ],
        );
      });

  /// O arquivo só traz os títulos que já se usaram, e a escrita oferece os três:
  /// os que faltam têm a cara que o computador dá a eles, a de fábrica do motor.
  static Map<String, TextLook> _withHeadings(Map<String, TextLook> styles) {
    final base = styles['Heading'];
    for (final (name, size, top) in const [
      ('Heading 1', 1.3, 0.42),
      ('Heading 2', 1.15, 0.35),
      ('Heading 3', 1.01, 0.25),
    ]) {
      styles[name] ??= TextLook(
        bold: true,
        font: base?.font,
        size: (base?.size ?? 14) * size,
        color: base?.color,
        top: top,
        bottom: 0.21,
      );
    }
    return styles;
  }

  final ParaDoc doc;
  final List<List<TextRun>> notes;

  /// As conversas da cópia, com o parágrafo de agora.
  final List<BookThread> threads;

  /// As sugestões por decidir, e o parágrafo de cada marca (D-161).
  final List<BookSuggestion> suggestions;
  final Map<String, int> changesAt;

  /// O que cada parágrafo mostra, e a cara dele.
  late final List<List<TextBlock>> blocks;
  late final List<TextBlock> frames;

  /// Os estilos do documento, e os que se oferecem a quem escreve.
  final Map<String, TextLook> styles;
  final List<String> offered;
  late final Set<String> fonts;

  /// O corpo do livro, em pontos.
  final double bodySize;
}
