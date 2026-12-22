// O livro (Fase 3, D-071): uma pasta `.psitobook` com o `livro.json` e um ODT
// por capítulo.
//
//   Dustland.psitobook/
//     livro.json      o título, a árvore (partes e capítulos), o status, o
//                     rótulo, a sinopse e as palavras de cada capítulo
//     capitulos/      001-a-poeira.odt, ...
//     lixeira/        o que se apagou no fichário (nunca se apaga de vez)
//
// A ordem é a do `livro.json`; o número no nome do arquivo é só para quem
// olha a pasta. Só o capítulo da tela (e os das abas) fica no motor.
//
// O livro planejado (Etapa 13, D-111): o `livro.json` também guarda o que é
// estrutura (as batidas de cada capítulo, as fichas das notas) e as listas
// de documentos fora do manuscrito (os rascunhos em `rascunhos/`, a
// referência em `referencia/`, o corpo das notas em `notas/`). O
// `chapters` continua só o manuscrito: o compilar, a busca, as metas e a
// contagem não mudam. É o Repository do livro: quem lê e grava é o
// `book_io.dart`, de forma atômica.
import 'dart:math';

import 'goals.dart';

/// Parte ou capítulo.
enum BookNodeKind { part, chapter }

/// O tipo de uma nota (D-082). O nome no `livro.json` é o [key].
enum NoteKind {
  character('personagem'),
  place('lugar'),
  faction('faccao'),
  term('termo'),
  timeline('linha-do-tempo');

  const NoteKind(this.key);

  /// Como fica no `livro.json` (e no cabeçalho das notas antigas em `.md`).
  final String key;

  static NoteKind parse(String? key) => NoteKind.values.firstWhere(
    (k) => k.key == key?.trim().toLowerCase(),
    orElse: () => NoteKind.character,
  );
}

/// Uma batida de um capítulo (D-112): um item curto do plano, com "feita".
class Beat {
  /// Uma batida nova ganha um id sorteado.
  Beat(this.text, {this.done = false, String? id}) : _id = id ?? newBeatId();

  String text;
  bool done;
  String _id;

  /// Único no livro e estável (D-121): mudar o texto, marcar ou mover a
  /// batida não o troca. É por ele que o telefone e o computador sabem que
  /// falam da mesma batida.
  String get id => _id;

  Map<String, Object?> toJson() => {'id': id, 'texto': text, 'feita': done};

  static Beat? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    final text = j['texto'];
    if (text is! String) return null;
    final id = j['id'];
    // Sem id (um livro de antes da versão 3), fica vazio até o
    // [Book.fromJson] dar um.
    return Beat(text, done: j['feita'] == true, id: id is String ? id : '');
  }
}

final _random = Random();

/// Um id para uma batida nova: 64 bits sorteados.
String newBeatId() {
  String part() => _random.nextInt(1 << 32).toRadixString(16).padLeft(8, '0');
  return 'b${part()}${part()}';
}

/// O id de uma batida que veio sem um: sai do capítulo e do texto (FNV-1a),
/// e não de um sorteio, para dois aparelhos que leem o mesmo arquivo chegarem
/// ao mesmo id sem gravar nada.
String _derivedBeatId(String nodeId, String text) {
  var h = 0x811c9dc5;
  for (final c in '$nodeId\n$text'.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return 't${h.toRadixString(16).padLeft(8, '0')}';
}

/// A ficha de uma nota (D-114): o nome, o tipo e os apelidos ficam no
/// `livro.json`; o corpo é um ODT ([file], relativo à pasta do livro).
class BookNote {
  BookNote({
    required this.id,
    required this.name,
    this.kind = NoteKind.character,
    List<String> aliases = const [],
    required this.file,
  }) : aliases = List.of(aliases);

  final String id;
  String name;
  NoteKind kind;
  List<String> aliases;

  /// O nome do arquivo não segue o nome da nota (D-082).
  final String file;

  /// O nome e os apelidos: o que um `[[...]]` e o "Neste capítulo" aceitam.
  Iterable<String> get names sync* {
    yield name;
    yield* aliases;
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'nome': name,
    'tipo': kind.key,
    if (aliases.isNotEmpty) 'apelidos': aliases,
    'arquivo': file,
  };

  static BookNote? fromJson(Object? j) {
    if (j is! Map<String, Object?>) return null;
    final id = j['id'], name = j['nome'], file = j['arquivo'];
    if (id is! String || name is! String || file is! String) return null;
    return BookNote(
      id: id,
      name: name,
      kind: NoteKind.parse(j['tipo'] as String?),
      aliases: [
        for (final a in (j['apelidos'] as List<Object?>? ?? const []))
          if (a is String && a.trim().isNotEmpty) a.trim(),
      ],
      file: file,
    );
  }
}

/// O que um documento aberto é para o livro (D-113): o título da aba, os
/// instantâneos e a barra de estado dependem disso.
enum BookDocKind { chapter, draft, reference, note }

/// Um documento do livro achado pelo caminho: o tipo, o id e o título (o
/// nome, numa nota).
typedef BookDoc = ({BookDocKind kind, String id, String title});

/// Onde o capítulo está na escrita.
enum ChapterStatus { draft, revision, done }

/// A regra com que as palavras dos capítulos foram contadas (`odfWordCount`).
/// Sobe quando a regra muda: um capítulo gravado com outra é recontado uma
/// vez, ao abrir o livro. 1: cada pedaço entre espaços (os travessões soltos
/// contavam); 2: a do LibreOffice, com o travessão e a meia-risca separando.
const wordCountRule = 2;

class BookNode {
  BookNode({
    required this.id,
    required this.kind,
    required this.title,
    this.file,
    this.status = ChapterStatus.draft,
    this.label,
    this.synopsis = '',
    this.words = 0,
    this.wordsStamp = 0,
    this.scenes = const [],
    this.comments = 0,
    this.pinned = false,
    List<Beat>? beats,
    List<BookNode>? children,
  }) : beats = beats ?? [],
       children = children ?? [];

  /// Único no livro e estável (o arquivo pode mudar de nome).
  final String id;
  final BookNodeKind kind;
  String title;

  /// O ODT do capítulo, relativo à pasta do livro ("capitulos/001-x.odt").
  String? file;
  ChapterStatus status;

  /// O rótulo de cor: o índice nos rótulos do tema (`labels`); null sem rótulo.
  int? label;
  String synopsis;

  /// As palavras do capítulo, e a data do arquivo (milissegundos) em que
  /// foram contadas: só se reconta o que mudou.
  int words;
  int wordsStamp;

  /// O começo de cada cena do capítulo (D-079), lido com as palavras: o
  /// fichário mostra as cenas dos capítulos fechados sem abri-los.
  List<String> scenes;

  /// Os comentários abertos (D-088), contados com as palavras.
  int comments;

  /// Os capítulos de uma parte (os capítulos não têm filhos na Etapa 1).
  final List<BookNode> children;

  /// As batidas do capítulo (D-112), na ordem do plano. Uma parte não tem.
  final List<Beat> beats;

  /// Uma referência fixa (D-113): abre com o livro, e o limite de abas não
  /// a descarrega. Só vale na lista `references`.
  bool pinned;

  bool get isPart => kind == BookNodeKind.part;

  Map<String, Object?> toJson() => {
    'id': id,
    'tipo': isPart ? 'parte' : 'capitulo',
    'titulo': title,
    if (file != null) 'arquivo': file,
    if (!isPart) 'status': status.name,
    if (label != null) 'rotulo': label,
    if (synopsis.isNotEmpty) 'sinopse': synopsis,
    if (!isPart) 'palavras': words,
    if (!isPart) 'palavrasEm': wordsStamp,
    if (!isPart) 'regraContagem': wordCountRule,
    if (scenes.isNotEmpty) 'cenas': scenes,
    if (!isPart) 'comentarios': comments,
    if (!isPart && beats.isNotEmpty)
      'batidas': [for (final b in beats) b.toJson()],
    if (pinned) 'fixa': true,
    if (isPart) 'filhos': [for (final c in children) c.toJson()],
  };

  static BookNode fromJson(Map<String, Object?> j) {
    final part = j['tipo'] == 'parte';
    return BookNode(
      id: j['id'] as String,
      kind: part ? BookNodeKind.part : BookNodeKind.chapter,
      title: j['titulo'] as String? ?? '',
      file: j['arquivo'] as String?,
      status:
          ChapterStatus.values.asNameMap()[j['status']] ?? ChapterStatus.draft,
      label: (j['rotulo'] as num?)?.toInt(),
      synopsis: j['sinopse'] as String? ?? '',
      words: (j['palavras'] as num?)?.toInt() ?? 0,
      // Um livro de antes dos comentários, ou de outra regra de contagem,
      // reconta tudo uma vez.
      wordsStamp:
          j['comentarios'] == null ||
              (j['regraContagem'] as num?)?.toInt() != wordCountRule
          ? 0
          : (j['palavrasEm'] as num?)?.toInt() ?? 0,
      comments: (j['comentarios'] as num?)?.toInt() ?? 0,
      scenes: [
        for (final c in (j['cenas'] as List<Object?>? ?? const []))
          if (c is String) c,
      ],
      pinned: j['fixa'] == true,
      beats: [
        if (!part)
          for (final b in (j['batidas'] as List<Object?>? ?? const []))
            ?Beat.fromJson(b),
      ],
      children: [
        if (part)
          for (final c in (j['filhos'] as List<Object?>? ?? const []))
            fromJson(c as Map<String, Object?>),
      ],
    );
  }
}

class Book {
  Book({
    required this.title,
    this.author = '',
    this.goals = const BookGoals(),
    List<BookNode>? nodes,
    List<BookNode>? drafts,
    List<BookNode>? references,
    List<BookNote>? notes,
  }) : nodes = nodes ?? [],
       drafts = drafts ?? [],
       references = references ?? [],
       notes = notes ?? [];

  /// A versão do formato do `livro.json`. 1: a árvore; 2 (Etapa 13, D-111):
  /// as batidas, os rascunhos, a referência e as fichas das notas; 3 (D-121):
  /// o id de cada batida. Ler uma versão menor dá as listas vazias e os ids
  /// que faltam; gravar sempre escreve esta.
  static const formatVersion = 3;

  String title;
  String author;

  /// As metas (D-083): as palavras do livro, o prazo e as do dia.
  BookGoals goals;

  /// A árvore, no primeiro nível: partes e capítulos fora de partes.
  final List<BookNode> nodes;

  /// Os rascunhos (D-113): capítulos fora do manuscrito, em `rascunhos/`.
  final List<BookNode> drafts;

  /// A referência (D-113): a Bíblia, as regras do mundo, o tom, em
  /// `referencia/`.
  final List<BookNode> references;

  /// As fichas das notas (D-114); o corpo de cada uma é um ODT em `notas/`.
  final List<BookNote> notes;

  /// Todos os capítulos, na ordem do livro.
  Iterable<BookNode> get chapters sync* {
    for (final n in nodes) {
      if (n.isPart) {
        yield* n.children;
      } else {
        yield n;
      }
    }
  }

  int get words => chapters.fold(0, (s, c) => s + c.words);

  /// O nó [id] e a lista em que ele está (a do livro ou a de uma parte).
  (BookNode, List<BookNode>)? find(String id) {
    for (final n in nodes) {
      if (n.id == id) return (n, nodes);
      for (final c in n.children) {
        if (c.id == id) return (c, n.children);
      }
    }
    return null;
  }

  /// O nó [id] em qualquer lugar do livro: a árvore, os rascunhos ou a
  /// referência (renomear, a sinopse, as batidas de um rascunho).
  BookNode? findAny(String id) {
    final inTree = find(id)?.$1;
    if (inTree != null) return inTree;
    for (final n in drafts) {
      if (n.id == id) return n;
    }
    for (final n in references) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// A parte que tem [id]; null no primeiro nível.
  BookNode? parentOf(String id) {
    for (final n in nodes) {
      if (n.children.any((c) => c.id == id)) return n;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'formato': 'psito-quill-livro',
    'versao': formatVersion,
    'titulo': title,
    if (author.isNotEmpty) 'autor': author,
    if (!goals.isEmpty) 'metas': goals.toJson(),
    'arvore': [for (final n in nodes) n.toJson()],
    if (drafts.isNotEmpty) 'rascunhos': [for (final n in drafts) n.toJson()],
    if (references.isNotEmpty)
      'referencia': [for (final n in references) n.toJson()],
    if (notes.isNotEmpty) 'notas': [for (final n in notes) n.toJson()],
  };

  /// Lança [FormatException] se não é um `livro.json`.
  static Book fromJson(Map<String, Object?> j) {
    if (j['formato'] != 'psito-quill-livro') {
      throw const FormatException('não é um livro do Quill');
    }
    final book = Book(
      title: j['titulo'] as String? ?? '',
      author: j['autor'] as String? ?? '',
      goals: BookGoals.fromJson(j['metas']),
      nodes: [
        for (final n in (j['arvore'] as List<Object?>? ?? const []))
          BookNode.fromJson(n as Map<String, Object?>),
      ],
      drafts: _chapterList(j['rascunhos']),
      references: _chapterList(j['referencia']),
      notes: [
        for (final n in (j['notas'] as List<Object?>? ?? const []))
          ?BookNote.fromJson(n),
      ],
    );
    _fillBeatIds(book);
    return book;
  }

  /// Dá um id às batidas que vieram sem um, ou com um repetido (um arquivo
  /// mexido à mão): a primeira fica com ele.
  static void _fillBeatIds(Book book) {
    final taken = <String>{};
    final missing = <(BookNode, Beat)>[];
    for (final n
        in book.chapters.followedBy(book.drafts).followedBy(book.references)) {
      for (final b in n.beats) {
        if (b.id.isEmpty || !taken.add(b.id)) missing.add((n, b));
      }
    }
    for (final (n, b) in missing) {
      final base = _derivedBeatId(n.id, b.text);
      var id = base;
      // Duas batidas iguais no mesmo capítulo: a ordem as separa.
      for (var i = 2; !taken.add(id); i++) {
        id = '$base-$i';
      }
      b._id = id;
    }
  }

  /// Uma lista de capítulos fora da árvore (sem partes).
  static List<BookNode> _chapterList(Object? raw) => [
    for (final n in (raw as List<Object?>? ?? const []))
      if (n is Map<String, Object?> && n['tipo'] != 'parte')
        BookNode.fromJson(n),
  ];
}
