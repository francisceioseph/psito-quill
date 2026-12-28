// Command: cada ação do editor existe uma vez só, aqui.
//
// A faixa, os menus do tema 97, a paleta (Ctrl+K), os atalhos e os plugins
// leem deste registro.
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../diagnostics/diagnostic_log.dart';

/// Os dois jogos de atalhos do plano (seção 5.4).
enum ShortcutScheme { wordPt, wordEn }

class Command {
  const Command({
    required this.id,
    required this.label,
    required this.icon,
    required this.run,
    this.shortcuts = const {},
    this.isActive,
    this.canRun,
  });

  final String id;

  /// Rótulo já traduzido (vem da l10n de quem registra).
  final String label;
  final IconData icon;
  final VoidCallback run;
  final Map<ShortcutScheme, SingleActivator> shortcuts;

  /// Para comandos que ligam e desligam (negrito): o estado vem do motor.
  final bool Function()? isActive;
  final bool Function()? canRun;

  bool get enabled => canRun?.call() ?? true;
  bool get active => isActive?.call() ?? false;
}

class CommandRegistry extends ChangeNotifier {
  // O campo é privado (o setter avisa os ouvintes); o parâmetro, não.
  // ignore: prefer_initializing_formals
  CommandRegistry({this._scheme = ShortcutScheme.wordPt});

  ShortcutScheme _scheme;
  ShortcutScheme get scheme => _scheme;
  set scheme(ShortcutScheme value) {
    if (value == _scheme) return;
    _scheme = value;
    notifyListeners();
  }

  final Map<String, Command> _commands = {};

  /// Os atalhos que a pessoa escolheu (D-093), por cima do jogo: o id e o
  /// atalho; null tira o do jogo.
  Map<String, SingleActivator?> _overrides = const {};
  Map<String, SingleActivator?> get overrides => _overrides;
  set overrides(Map<String, SingleActivator?> value) {
    _overrides = Map.unmodifiable(value);
    notifyListeners();
  }

  void register(Command command) {
    if (_commands.containsKey(command.id)) {
      throw ArgumentError('comando repetido: ${command.id}');
    }
    _commands[command.id] = command;
    revision++;
    notifyListeners();
  }

  /// Tira um comando (o de um plugin desligado). O atalho que a pessoa escolheu
  /// para ele fica nas preferências, e vale de novo se ele voltar.
  void unregister(String id) {
    if (_commands.remove(id) == null) return;
    revision++;
    notifyListeners();
  }

  /// Sobe quando um comando entra ou sai: a faixa memoizada olha (D-037).
  int revision = 0;

  /// Os comandos dos plugins ligados (D-122), na ordem em que entraram.
  List<String> get pluginCommandIds => [
    for (final id in _commands.keys)
      if (id.startsWith('plugin:')) id,
  ];

  Command? operator [](String id) => _commands[id];
  Iterable<Command> get all => _commands.values;

  /// O atalho de agora: o escolhido pela pessoa, ou o do jogo.
  SingleActivator? shortcutOf(String id) => _overrides.containsKey(id)
      ? _overrides[id]
      : _commands[id]?.shortcuts[scheme];

  /// O do jogo, sem o escolhido.
  SingleActivator? defaultShortcutOf(String id) =>
      _commands[id]?.shortcuts[scheme];

  /// O atalho para mostrar: "Ctrl+Shift+N", "F12". null se não tem.
  String? shortcutLabelOf(String id) => switch (shortcutOf(id)) {
    null => null,
    final a => activatorLabel(a),
  };

  /// Os atalhos que valem para [id]: o de agora e, se ainda é o do jogo, as
  /// variantes dele em outros teclados (B3, [variantsOf]).
  Iterable<SingleActivator> _activatorsOf(String id) sync* {
    final a = shortcutOf(id);
    if (a == null) return;
    yield a;
    if (!_overrides.containsKey(id)) yield* variantsOf(a);
  }

  /// O comando (outro que [except]) que já usa [a] agora, ou uma variante.
  Command? commandWithShortcut(SingleActivator a, {String? except}) {
    for (final c in _commands.values) {
      if (c.id == except) continue;
      if (_activatorsOf(c.id).any((x) => sameActivator(x, a))) return c;
    }
    return null;
  }

  /// "Negrito (Ctrl+N)", para a dica dos botões.
  String tooltipOf(String id) {
    final c = _commands[id];
    if (c == null) return id;
    final s = shortcutLabelOf(id);
    return s == null ? c.label : '${c.label} ($s)';
  }

  /// O comando cujo atalho (no jogo atual) é esta tecla.
  Command? match(KeyEvent event, HardwareKeyboard keyboard) {
    if (event is KeyUpEvent) return null;
    for (final c in _commands.values) {
      if (_activatorsOf(c.id).any((a) => a.accepts(event, keyboard))) return c;
    }
    return null;
  }

  /// Roda pelo id. Devolve false se não existe ou não pode agora.
  bool run(String id) {
    final c = _commands[id];
    if (c == null || !c.enabled) return false;
    // Só o id, uma constante do código (D-118), e o de um plugin entra sem
    // nome nenhum; desligado, nada.
    diagnostics?.command(id);
    c.run();
    return true;
  }
}

/// A mesma tecla em outro teclado (B3): o Ctrl+= é também o Ctrl+Shift+= (o
/// "+" do ABNT2, que o GTK entrega como `add`) e o Ctrl+numpadAdd; o "-" e o
/// "0" têm o do teclado numérico. Valem enquanto o atalho é o do jogo: um
/// atalho escolhido pela pessoa (D-093) as tira. É uma tabela por tecla, e
/// vale para qualquer comando, também os de plugins.
List<SingleActivator> variantsOf(SingleActivator a) {
  SingleActivator with_(LogicalKeyboardKey k, {bool? shift}) => SingleActivator(
    k,
    control: a.control,
    alt: a.alt,
    shift: shift ?? a.shift,
    meta: a.meta,
  );
  if (a.trigger == LogicalKeyboardKey.equal && !a.shift) {
    return [
      with_(LogicalKeyboardKey.equal, shift: true),
      with_(LogicalKeyboardKey.add, shift: true),
      with_(LogicalKeyboardKey.numpadAdd),
    ];
  }
  if (a.trigger == LogicalKeyboardKey.minus) {
    return [with_(LogicalKeyboardKey.numpadSubtract)];
  }
  if (a.trigger == LogicalKeyboardKey.digit0) {
    return [with_(LogicalKeyboardKey.numpad0)];
  }
  return const [];
}

/// "Ctrl+Shift+N", "F12".
String activatorLabel(SingleActivator a) {
  final key = switch (a.trigger) {
    LogicalKeyboardKey.equal => '+',
    LogicalKeyboardKey.minus => '-',
    final k => k.keyLabel.length == 1 ? k.keyLabel.toUpperCase() : k.keyLabel,
  };
  return [
    if (a.control) 'Ctrl',
    if (a.alt) 'Alt',
    if (a.shift) 'Shift',
    key,
  ].join('+');
}

bool sameActivator(SingleActivator? a, SingleActivator? b) =>
    a != null &&
    b != null &&
    a.trigger == b.trigger &&
    a.control == b.control &&
    a.alt == b.alt &&
    a.shift == b.shift &&
    a.meta == b.meta;

/// Como o atalho escolhido fica nas preferências: `ctrl,alt,shift,keyId`
/// (os três em 0 ou 1); "" é sem atalho.
String encodeActivator(SingleActivator? a) => a == null
    ? ''
    : '${a.control ? 1 : 0},${a.alt ? 1 : 0},${a.shift ? 1 : 0},${a.trigger.keyId}';

/// O inverso; null para "" ou um texto que não serve.
SingleActivator? decodeActivator(String text) {
  final p = text.split(',');
  if (p.length != 4) return null;
  final id = int.tryParse(p[3]);
  if (id == null) return null;
  final key = LogicalKeyboardKey.findKeyByKeyId(id) ?? LogicalKeyboardKey(id);
  return SingleActivator(
    key,
    control: p[0] == '1',
    alt: p[1] == '1',
    shift: p[2] == '1',
  );
}
