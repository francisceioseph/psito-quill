// Onde a pessoa parou em cada livro (D-119): o documento da tela e o ponto do
// cursor, em ~/.config/psito-quill/lugares.json.
//
// Memento fora do livro: o lugar é desta máquina, e o `livro.json` é do
// livro (ele se copia e se sincroniza; o cursor de ontem não). Vale a regra
// dos recentes (D-041): com "Guardar os arquivos recentes" desligado, nada
// vai ao disco, e o que havia é apagado.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset;

/// O documento (o id de um capítulo ou de um rascunho) e o ponto do cursor
/// nele, em twips; null: no começo.
typedef BookPlace = ({String id, Offset? at});

class BookPlaces {
  BookPlaces(this.store, {this.max = 10, bool keep = true}) : _keep = keep {
    keep ? _load() : _forget();
  }

  final File store;
  final int max;
  bool _keep;

  /// A pasta do livro e o lugar nele, do mais recente para o mais antigo.
  final _places = <String, BookPlace>{};

  bool get keep => _keep;
  set keep(bool v) {
    if (v == _keep) return;
    _keep = v;
    v ? _save() : _forget();
  }

  BookPlace? of(String dir) => _places[dir];

  void put(String dir, BookPlace place) {
    if (_places[dir] == place && _places.keys.first == dir) return;
    final rest = {..._places}..remove(dir);
    _places
      ..clear()
      ..[dir] = place
      ..addEntries(rest.entries.take(max - 1));
    if (_keep) _save();
  }

  void _forget() {
    try {
      if (store.existsSync()) store.deleteSync();
    } on FileSystemException {
      // Sem permissão: não há o que fazer.
    }
  }

  void _load() {
    try {
      final json = jsonDecode(store.readAsStringSync()) as Map;
      for (final MapEntry(:key, :value) in json.entries.take(max)) {
        if (value case {'doc': final String id}) {
          _places[key as String] = (
            id: id,
            at: switch (value) {
              {'x': final num x, 'y': final num y} => Offset(
                x.toDouble(),
                y.toDouble(),
              ),
              _ => null,
            },
          );
        }
      }
    } on Object {
      // Sem arquivo, ou estragado: começa vazio.
    }
  }

  void _save() {
    try {
      store.parent.createSync(recursive: true);
      store.writeAsStringSync(
        jsonEncode({
          for (final MapEntry(:key, :value) in _places.entries)
            key: {
              'doc': value.id,
              if (value.at case final at?) ...{
                'x': at.dx.round(),
                'y': at.dy.round(),
              },
            },
        }),
      );
    } on FileSystemException {
      // Sem onde gravar: o lugar vale só para esta sessão.
    }
  }
}
