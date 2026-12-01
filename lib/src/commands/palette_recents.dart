// Os recentes da busca única (B6, emenda ao D-050): as regras puras, sem
// widget nem arquivo.
import 'command_registry.dart';

/// [list] com [item] na frente, sem repetir e com no máximo [max]. Um texto
/// vazio não entra.
List<String> pushRecent(List<String> list, String item, {int max = 8}) {
  final text = item.trim();
  if (text.isEmpty) return list;
  return [text, ...list.where((e) => e != text)].take(max).toList();
}

/// Os comandos recentes que ainda existem e podem rodar agora, na ordem. Um
/// que sumiu (um plugin desligado) ou que não pode rodar sai da lista, como
/// já sai da lista de comandos.
List<Command> recentCommands(CommandRegistry r, List<String> ids) => [
  for (final id in ids)
    if (r[id] case final c? when c.enabled) c,
];
