// Os livros que estão no telefone, e onde a leitura parou em cada um.
//
//   <pasta particular>/
//     livros/<nome>.psitobook/   a cópia, como veio do computador
//     estado.json                o tamanho do texto e o ponto de cada capítulo
//
//     fontes/                    as fontes que os livros usam (`fonts.dart`)
//     escrito/<nome>.json        o que se escreveu aqui (`pending.dart`)
//
// Padrão Repository. A cópia é só para ler (B2): o que muda aqui é trocá-la
// inteira ou tirá-la. Quem a troca é a pessoa ou o acerto com o computador
// (`sync.dart`).
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:psito_quill_book/book.dart';
import 'package:psito_quill_book/book_io.dart';
import 'package:psito_quill_book/comments.dart' show CommentKey;
import 'package:psito_quill_book/goals.dart' show dayKey;
import 'package:psito_quill_sync/packet.dart' show DayWords;

import 'desk.dart';
import 'fonts.dart';
import 'pending.dart';
import 'phone.dart';
import 'proposals.dart';

/// Um livro na lista: a pasta e o que se mostra dele. [title] é null se o
/// `livro.json` não se lê.
typedef ShelfBook = ({String dir, String? title, String author, int words});

/// O texto aberto para escrever. A sincronização pode mandá-lo no meio
/// (D-137): ela pede que ele se guarde, e avisa que o que está guardado é a
/// base nova.
abstract interface class LiveText {
  void flush();
  void rebase();
}

class Library extends ChangeNotifier {
  Library(this._phone, this._root);

  final Phone _phone;
  final String _root;

  /// O que se escreveu aqui e ainda não foi para o computador.
  late final pending = Pending(_root);

  /// O que a IA propôs para os livros, e as respostas daqui (D-166).
  late final proposals = Proposals(_root);

  /// As fontes dos livros.
  late final fonts = FontShelf(_root);

  /// Se o livro da pasta de nome dado veio do computador pareado: só nele se
  /// escreve, porque só dele o texto tem para onde ir.
  bool Function(String folder) isLinked = (_) => false;

  /// O computador pareado, para o que só ele tem.
  Desk? desk;

  /// As respostas começadas e não guardadas, enquanto o app está aberto.
  final _replies = <CommentKey, String>{};
  String replyOf(CommentKey k) => _replies[k] ?? '';
  void keepReply(CommentKey k, String text) =>
      text.isEmpty ? _replies.remove(k) : _replies[k] = text;

  List<ShelfBook> books = const [];

  /// Uma cópia em andamento: o botão espera.
  bool bringing = false;

  /// O passo do tamanho do texto, de 0 a [maxTextStep].
  int textStep = defaultTextStep;
  static const maxTextStep = 6;
  static const defaultTextStep = 2;

  /// Mostrar o livro com as fontes e os estilos dele; senão, com a letra de
  /// leitura do app.
  bool bookLook = true;

  /// Alinhar como no livro: justificado, se ele é.
  bool bookAlign = false;

  /// Trocar as aspas, os hífens e os três pontos ao escrever.
  bool smartMarks = true;

  /// Por livro (o nome da pasta): o último capítulo e o parágrafo de cada um.
  final _places =
      <String, ({String last, Map<String, int> points, String excerpt})>{};

  /// O livro aberto por último (o nome da pasta): o app abre nele (D-140).
  String? _lastBook;

  /// Uma ideia começada e não guardada: a folha de anotar a mostra de novo.
  String jot = '';

  String get _shelf => '$_root/livros';
  static const _stateFile = 'estado.json';
  static const _oldSuffix = '.antigo';
  static const incomingPrefix = 'entrada-';

  /// Lê os livros e o estado do disco.
  void load() {
    _repair();
    _readState();
    _readShelf();
  }

  /// Uma queda no meio de uma troca: a cópia velha volta se a nova não chegou
  /// ao lugar, e as entradas pela metade saem.
  void _repair() {
    Directory(_shelf).createSync(recursive: true);
    for (final d in Directory(_root).listSync().whereType<Directory>()) {
      if (nameOf(d.path).startsWith(incomingPrefix)) {
        // Já inteira quando caiu: a troca acaba agora.
        if (File('${d.path}/$_readyFile').existsSync()) _finishPatch(d.path);
        if (d.existsSync()) d.deleteSync(recursive: true);
      }
    }
    for (final d in Directory(_shelf).listSync().whereType<Directory>()) {
      if (!d.path.endsWith(_oldSuffix)) continue;
      final home = d.path.substring(0, d.path.length - _oldSuffix.length);
      if (Directory(home).existsSync()) {
        d.deleteSync(recursive: true);
      } else {
        d.renameSync(home);
      }
    }
  }

  void _readShelf() {
    final out = <ShelfBook>[];
    for (final d in Directory(_shelf).listSync().whereType<Directory>()) {
      final b = _tryRead(d.path);
      out.add((
        dir: d.path,
        title: b?.title,
        author: b?.author ?? '',
        words: b?.words ?? 0,
      ));
    }
    out.sort((a, b) => nameOf(a.dir).compareTo(nameOf(b.dir)));
    books = out;
    notifyListeners();
  }

  static Book? _tryRead(String dir) {
    try {
      return readBook(dir);
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    } on TypeError {
      // Um JSON que vale, mas não tem a forma de um livro.
      return null;
    }
  }

  /// O livro da pasta [dir]; null se não se lê.
  Book? open(String dir) => _tryRead(dir);

  /// Pede uma pasta e guarda a cópia; a que já existe com o mesmo nome é
  /// trocada. Devolve o título, ou null se a pessoa desistiu. Lança
  /// [NotABookException], ou o erro da cópia.
  Future<String?> bring() async {
    if (bringing) return null;
    bringing = true;
    notifyListeners();
    try {
      final got = await _phone.pickBook();
      if (got == null) return null;
      final book = _tryRead(got.dir);
      if (book == null) {
        Directory(got.dir).deleteSync(recursive: true);
        throw const NotABookException();
      }
      _putOnShelf(got.dir, _folderFor(got.name, book));
      return book.title;
    } finally {
      bringing = false;
      _readShelf();
    }
  }

  static String _folderFor(String name, Book book) =>
      name.endsWith(bookExtension) &&
          name.length <= 120 &&
          !name.contains(RegExp(r'[/\x00-\x1f]'))
      ? name
      : bookFolderName(book.title);

  void _putOnShelf(String from, String name) {
    final home = Directory('$_shelf/$name');
    final old = Directory('${home.path}$_oldSuffix');
    if (home.existsSync()) home.renameSync(old.path);
    Directory(from).renameSync(home.path);
    if (old.existsSync()) old.deleteSync(recursive: true);
  }

  /// Uma pasta de entrada nova, vazia (ainda não existe no disco).
  String newIncoming() {
    final d = Directory('$_root/${incomingPrefix}rede');
    if (d.existsSync()) d.deleteSync(recursive: true);
    return d.path;
  }

  /// A pasta do livro [folder] na estante, se está lá.
  String? dirOf(String folder) {
    final d = '$_shelf/$folder';
    return Directory(d).existsSync() ? d : null;
  }

  /// A cópia que já está aqui do livro da pasta de entrada [from]: a de
  /// [folder] que tem com ele algum documento em comum. Um livro diferente
  /// com o mesmo nome não é trocado.
  bool sameBook(String from, String folder) {
    final a = _tryRead(from);
    final home = dirOf(folder);
    final b = home == null ? null : _tryRead(home);
    if (a == null || b == null) return false;
    final ids = _docIds(b);
    return _docIds(a).any(ids.contains);
  }

  static Set<String> _docIds(Book b) => {
    for (final c in b.chapters) c.id,
    for (final d in [...b.drafts, ...b.references]) d.id,
    for (final n in b.notes) n.id,
  };

  /// Põe na estante o livro que chegou em [from]: no lugar de [current] (o
  /// nome da pasta), ou numa pasta nova com o nome [wanted]. Devolve o nome
  /// da pasta. Lança [NotABookException].
  String place(String from, {String? current, required String wanted}) {
    final book = _tryRead(from);
    if (book == null) throw const NotABookException();
    var name = current;
    if (name == null || dirOf(name) == null) {
      name = _folderFor(wanted, book);
      if (dirOf(name) != null && !sameBook(from, name)) {
        final base = name.substring(0, name.length - bookExtension.length);
        for (var i = 2; dirOf(name!) != null; i++) {
          name = '$base $i$bookExtension';
        }
      }
    }
    _putOnShelf(from, name);
    versions[name] = (versions[name] ?? 0) + 1;
    _readShelf();
    return name;
  }

  static const _readyFile = 'pronto.json';

  /// Põe no livro [folder] só o que mudou, vindo em [from] (D-137); [keep] é
  /// tudo o que o livro tem agora. Copiar o livro inteiro a cada pausa de quem
  /// escreve gastaria o telefone à toa.
  ///
  /// Uma lista gravada antes diz o que falta: uma queda no meio se completa ao
  /// abrir. O `livro.json` entra por último. Lança [NotABookException].
  void patch(String from, String folder, List<String> keep) {
    if (File('$from/$bookFileName').existsSync() && _tryRead(from) == null) {
      throw const NotABookException();
    }
    final tmp = File('$from/.$_readyFile')
      ..writeAsStringSync(
        jsonEncode({'livro': folder, 'arquivos': keep}),
        flush: true,
      );
    tmp.renameSync('$from/$_readyFile');
    _finishPatch(from);
    versions[folder] = (versions[folder] ?? 0) + 1;
    _readShelf();
  }

  void _finishPatch(String from) {
    final Object? j;
    try {
      j = jsonDecode(File('$from/$_readyFile').readAsStringSync());
    } on FormatException {
      return;
    }
    if (j case {
      'livro': final String folder,
      'arquivos': final List<Object?> files,
    }) {
      final home = '$_shelf/$folder', keep = files.whereType<String>().toSet();
      if (!Directory(home).existsSync()) return;
      for (final p in [
        for (final p in keep)
          if (p != bookFileName) p,
        bookFileName,
      ]) {
        final f = File('$from/$p');
        if (!f.existsSync()) continue;
        File('$home/$p').parent.createSync(recursive: true);
        f.renameSync('$home/$p');
      }
      for (final d in const ['capitulos', 'rascunhos', 'referencia', 'notas']) {
        final dir = Directory('$home/$d');
        if (!dir.existsSync()) continue;
        for (final f in dir.listSync().whereType<File>()) {
          if (!keep.contains('$d/${nameOf(f.path)}')) f.deleteSync();
        }
      }
      Directory(from).deleteSync(recursive: true);
    }
  }

  /// Quantas vezes o acerto trocou cada livro: quem o mostra lê de novo.
  final versions = <String, int>{};

  /// As leituras abertas: o texto não muda debaixo de quem lê.
  int _readers = 0;
  bool get isReading => _readers > 0;

  /// Os campos abertos: o que se escreve parte de uma base, e o pacote não se
  /// congela no meio.
  int _writers = 0;

  /// O texto aberto, que se deixa mandar no meio.
  LiveText? live;
  bool get isWriting => _writers > 0 || live != null;

  /// Há um campo que não se deixa mandar no meio (a ficha do capítulo).
  bool get isHeld => _writers > 0;
  void writerOpened() => _writers++;
  void writerClosed() => _writers--;

  /// A última leitura fechou.
  void Function()? onQuiet;
  void readerOpened() => _readers++;
  void readerClosed() {
    _readers--;
    if (_readers > 0) return;
    scheduleMicrotask(() {
      notifyListeners();
      onQuiet?.call();
    });
  }

  /// Apaga a cópia de [dir] e o ponto da leitura dela.
  void remove(String dir) {
    Directory(dir).deleteSync(recursive: true);
    _places.remove(nameOf(dir));
    _days.remove(nameOf(dir));
    pending.drop(nameOf(dir));
    proposals.drop(nameOf(dir));
    fonts.drop(nameOf(dir));
    _writeState();
    _readShelf();
  }

  // ---------------------------------------------------- quanto se escreveu --

  /// De onde se contam as palavras de hoje, por livro (D-141): a base é a do
  /// computador; num dia em que ele ainda não respondeu, a daqui.
  final _days = <String, DayWords>{};

  /// As palavras do capítulo [node], com as escritas aqui.
  int wordsOf(String folder, BookNode node) =>
      max(0, node.words + pending.grewOf(folder, node.id));

  /// As de hoje no livro: o que cada capítulo cresceu desde a base do dia.
  int writtenToday(String folder, Book book, {DateTime? now}) {
    final today = dayKey(now ?? DateTime.now());
    var day = _days[folder];
    if (day?.day != today) {
      day = _days[folder] = (
        day: today,
        base: {for (final c in book.chapters) c.id: wordsOf(folder, c)},
      );
      _writeState();
    }
    var sum = 0;
    for (final c in book.chapters) {
      // Cortar não é escrever ao contrário: quem encolheu conta zero.
      sum += max(0, wordsOf(folder, c) - (day!.base[c.id] ?? c.words));
    }
    return sum;
  }

  /// Um capítulo que o computador ainda não conhece: um novo conta desde o
  /// zero; o resto de um dividido já estava escrito.
  void startsAt(String folder, String id, int words) {
    final d = _days[folder];
    if (d == null) return;
    _days[folder] = (day: d.day, base: {...d.base, id: words});
    _writeState();
  }

  /// A base que o computador diz. A de outro dia não serve.
  void keepDay(String folder, DayWords day, {DateTime? now}) {
    final old = _days[folder];
    if (old != null && old.day == day.day) {
      // Os capítulos daqui que ele ainda não tem.
      day = (day: day.day, base: {...old.base, ...day.base});
    }
    if (day.day != dayKey(now ?? DateTime.now()) ||
        old?.day == day.day && mapEquals(old!.base, day.base)) {
      return;
    }
    _days[folder] = day;
    _writeState();
    notifyListeners();
  }

  // ------------------------------------------------- onde a leitura parou --

  /// O livro em que o app abre: o último ou, se só há um, ele. null: a
  /// estante.
  ShelfBook? get entry {
    final good = [
      for (final b in books)
        if (b.title != null) b,
    ];
    return good.where((b) => nameOf(b.dir) == _lastBook).firstOrNull ??
        (good.length == 1 ? good.single : null);
  }

  void opened(String dir) {
    if (_lastBook == nameOf(dir)) return;
    _lastBook = nameOf(dir);
    _writeState();
  }

  void keepJot(String text) {
    if (text == jot) return;
    jot = text;
    _writeState();
  }

  /// O começo do parágrafo em que a leitura parou no último capítulo.
  String excerptOf(String dir) => _places[nameOf(dir)]?.excerpt ?? '';

  /// O último capítulo lido no livro [dir]; null se nenhum.
  String? lastRead(String dir) => _places[nameOf(dir)]?.last;

  /// O parágrafo em que a leitura de [id] parou (0 no começo).
  int pointOf(String dir, String id) => _places[nameOf(dir)]?.points[id] ?? 0;

  /// Guarda o ponto. [isChapter]: só um capítulo vira o "Continuar lendo".
  void keepPoint(
    String dir,
    String id,
    int paragraph, {
    required bool isChapter,
    String text = '',
  }) {
    final before = _places[nameOf(dir)];
    if (before == null && !isChapter) return;
    final last = isChapter ? id : before!.last;
    final excerpt = isChapter ? _cut(text) : before!.excerpt;
    if (before?.last == last &&
        before?.points[id] == paragraph &&
        before?.excerpt == excerpt) {
      return;
    }
    _places[nameOf(dir)] = (
      last: last,
      points: {...?before?.points, id: paragraph},
      excerpt: excerpt,
    );
    _writeState();
    if (before?.last != last || before?.excerpt != excerpt) notifyListeners();
  }

  static String _cut(String text) {
    final t = text.trim();
    return t.length <= 140 ? t : t.substring(0, 140);
  }

  void setTextStep(int step) {
    final s = step.clamp(0, maxTextStep);
    if (s == textStep) return;
    textStep = s;
    _writeState();
    notifyListeners();
  }

  void setBookLook(bool on) {
    if (on == bookLook) return;
    bookLook = on;
    _writeState();
    notifyListeners();
  }

  void setBookAlign(bool on) {
    if (on == bookAlign) return;
    bookAlign = on;
    _writeState();
    notifyListeners();
  }

  /// Escrevendo, os outros parágrafos se apagam.
  bool focusMode = false;

  void setFocusMode(bool on) {
    if (on == focusMode) return;
    focusMode = on;
    _writeState();
    notifyListeners();
  }

  void setSmartMarks(bool on) {
    if (on == smartMarks) return;
    smartMarks = on;
    _writeState();
    notifyListeners();
  }

  void _readState() {
    try {
      final j = jsonDecode(File('$_root/$_stateFile').readAsStringSync());
      if (j is! Map<String, Object?>) return;
      if (j['texto'] case final int s) textStep = s.clamp(0, maxTextStep);
      bookLook = j['letra_do_livro'] != false;
      bookAlign = j['alinhar_como_no_livro'] == true;
      smartMarks = j['pontuacao'] != false;
      focusMode = j['foco'] == true;
      if (j['dias'] case final Map<String, Object?> all) {
        for (final MapEntry(:key, :value) in all.entries) {
          if (value case {
            'dia': final String day,
            'base': final Map<String, Object?> base,
          }) {
            _days[key] = (
              day: day,
              base: {
                for (final b in base.entries)
                  if (b.value case final int n) b.key: n,
              },
            );
          }
        }
      }
      if (j['ultimo_livro'] case final String b) _lastBook = b;
      if (j['ideia'] case final String t) jot = t;
      if (j['lugares'] case final Map<String, Object?> all) {
        for (final MapEntry(:key, :value) in all.entries) {
          if (value case {
            'ultimo': final String last,
            'pontos': final Map<String, Object?> points,
          }) {
            _places[key] = (
              last: last,
              points: {
                for (final p in points.entries)
                  if (p.value case final int n when n >= 0) p.key: n,
              },
              excerpt: switch (value['trecho']) {
                final String t => _cut(t),
                _ => '',
              },
            );
          }
        }
      }
    } on FileSystemException {
      return;
    } on FormatException {
      return;
    }
  }

  void _writeState() {
    final tmp = File('$_root/.$_stateFile.tmp');
    tmp.writeAsStringSync(
      jsonEncode({
        'versao': 1,
        'texto': textStep,
        'letra_do_livro': bookLook,
        'alinhar_como_no_livro': bookAlign,
        'pontuacao': smartMarks,
        'foco': focusMode,
        'dias': {
          for (final MapEntry(:key, :value) in _days.entries)
            key: {'dia': value.day, 'base': value.base},
        },
        'ultimo_livro': ?_lastBook,
        if (jot.isNotEmpty) 'ideia': jot,
        'lugares': {
          for (final MapEntry(:key, :value) in _places.entries)
            key: {
              'ultimo': value.last,
              'pontos': value.points,
              'trecho': value.excerpt,
            },
        },
      }),
      flush: true,
    );
    tmp.renameSync('$_root/$_stateFile');
  }
}

/// O último pedaço de um caminho.
String nameOf(String path) => path.substring(path.lastIndexOf('/') + 1);
