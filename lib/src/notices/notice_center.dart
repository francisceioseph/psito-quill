// Os avisos da sessão (D-168): um lugar só para o que o Quill conta à pessoa.
// Ficam na memória e somem quando o app fecha; nada vai para o disco.
import 'package:flutter/foundation.dart';

/// Quem mostra um resultado: [failed] diz que não deu certo.
typedef NoticeSink = void Function(String text, {bool failed});

/// Um aviso. Os repetidos viram um só, com a conta em [count].
class Notice {
  Notice._(this.id, this.text, {required this.problem, this.key});

  final int id;
  final String text;

  /// Algo que não deu certo: fica na tela até a pessoa fechar.
  final bool problem;

  /// O assunto, para quem o resolve depois ([NoticeCenter.resolve]).
  final String? key;

  /// O leitor de tela já o ouve em outro lugar (a barra de status).
  bool spoken = false;

  late DateTime at;
  int count = 1;
  bool unread = true;

  /// O botão do aviso na tela, e se ele continua valendo no painel.
  String? actionLabel;
  VoidCallback? action;
  bool keepsAction = true;
}

/// Mediator: os fluxos publicam, e a tela (o aviso no canto, o sino e o
/// painel) só lê.
class NoticeCenter extends ChangeNotifier {
  NoticeCenter({DateTime Function()? now}) : _now = now ?? DateTime.now;

  /// Quantos ficam guardados, e quantas falhas cabem na tela de uma vez.
  static const limit = 50, maxProblems = 2;

  final DateTime Function() _now;
  final _items = <Notice>[];
  final _toasts = <Notice>[];
  int _ids = 0;
  bool _open = false;

  /// Do mais novo para o mais velho.
  List<Notice> get items => _items;

  /// O que está na tela: as falhas ainda abertas e o último dos outros.
  List<Notice> get toasts => _toasts;

  int get unread => _items.where((n) => n.unread).length;
  bool get unreadProblem => _items.any((n) => n.unread && n.problem);

  /// O painel está na tela: o que chega já é visto nele.
  bool get open => _open;
  set open(bool value) {
    if (value == _open) return;
    _open = value;
    if (value) {
      _toasts.clear();
      for (final n in _items) {
        n.unread = false;
      }
    }
    notifyListeners();
  }

  /// Guarda o aviso e, com [show], o mostra no canto.
  void post(
    String text, {
    bool problem = false,
    bool show = true,
    bool spoken = false,
    String? key,
    String? actionLabel,
    VoidCallback? action,
    bool keepsAction = true,
  }) {
    final at = _items.indexWhere(
      (n) => n.text == text && n.problem == problem && n.key == key,
    );
    final notice = at < 0
        ? Notice._(++_ids, text, problem: problem, key: key)
        : (_items.removeAt(at)..count += 1);
    notice
      ..at = _now()
      ..unread = !_open
      ..spoken = spoken
      ..actionLabel = actionLabel
      ..action = action
      ..keepsAction = keepsAction;
    _items.insert(0, notice);
    if (_items.length > limit) {
      // As falhas são as últimas a sair.
      final old = _items.lastIndexWhere((n) => !n.problem);
      _toasts.remove(_items.removeAt(old > 0 ? old : _items.length - 1));
    }
    if (show && !_open) {
      // Só o último interessa: os comuns não fazem fila.
      _toasts.removeWhere((n) => n == notice || !problem && !n.problem);
      _toasts.insert(0, notice);
      final problems = _toasts.where((n) => n.problem).toList();
      for (final extra in problems.skip(maxProblems)) {
        _toasts.remove(extra);
      }
    }
    notifyListeners();
  }

  /// Sai da tela e fica no painel. Com [seen], a pessoa o fechou.
  void dismiss(Notice notice, {bool seen = false}) {
    final gone = _toasts.remove(notice);
    if (seen) notice.unread = false;
    if (gone || seen) notifyListeners();
  }

  /// O problema do assunto [key] passou: sai da tela sem a pessoa fechar.
  void resolve(String key) {
    final before = _toasts.length;
    _toasts.removeWhere((n) => n.problem && n.key == key);
    if (_toasts.length != before) notifyListeners();
  }

  /// O livro fechou: os botões que levavam a ele não levam a nada.
  void dropActions() {
    if (!_items.any((n) => n.action != null)) return;
    for (final n in _items) {
      n
        ..action = null
        ..actionLabel = null;
    }
    notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    _toasts.clear();
    notifyListeners();
  }
}
