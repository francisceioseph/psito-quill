// A busca única (D-050): uma palavra do texto ou um comando, num campo só.
// Ctrl+F, Ctrl+L e Ctrl+K abrem; o campo da ponta direita das abas também.
//
// Duas seções: "No documento" (as ocorrências, com a página e o trecho, da
// cópia temporária lida num isolate) e "Comandos" (os do registro, como a
// antiga paleta). Setas escolhem, Enter vai, Esc fecha. Substituir continua
// no painel Localizar (Ctrl+H), que o último item abre.
//
// Com um livro aberto (A4, emenda ao D-080), o "No documento" vira "Neste
// capítulo", e vem o "No livro": os outros capítulos, agrupados na ordem do
// livro, com até 5 ocorrências cada (a lista inteira fica no painel, "Com
// opções"). O livro espera uma pausa maior (500 ms) e roda pelo
// BookSearchRunner: uma busca de cada vez, e a última pergunta vale. O
// resultado vive só enquanto a busca está aberta.
//
// O campo nasce com a seleção do documento, quando ela chega (M4), se a
// pessoa ainda não digitou.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../l10n/gen/app_localizations.dart';
import '../../commands/command_registry.dart';
import '../../commands/commands_view.dart';
import '../../commands/menus.dart';
import '../../commands/palette_recents.dart';
import '../../commands/palette_search.dart';
import '../../book/book_search.dart';
import '../../document/document_controller.dart';
import '../../document/fodt.dart';
import '../atoms/w_label.dart';
import '../atoms/w_text_field.dart';
import '../tokens/tokens.dart';
import '../../book/book.dart';
import '../../book/book_docs.dart';
import '../book_doc_labels.dart';

/// O que a busca escolheu.
sealed class SearchChoice {
  const SearchChoice();
}

class RunCommand extends SearchChoice {
  const RunCommand(this.id);
  final String id;
}

class GoToHit extends SearchChoice {
  const GoToHit(this.hit);
  final TextHit hit;
}

/// Uma ocorrência num capítulo do livro (A4): quem abriu a busca abre o
/// capítulo e a seleciona (o `Workspace.openBookHit`).
class GoToBookHit extends SearchChoice {
  const GoToBookHit(this.chapterId, this.hit);
  final String chapterId;
  final TextHit hit;
}

/// Abrir um documento do livro pelo nome (Etapa 13): um capítulo, um
/// rascunho, uma referência ou uma nota.
class OpenBookDoc extends SearchChoice {
  const OpenBookDoc(this.doc);
  final BookDocEntry doc;
}

/// Abrir o painel Localizar e substituir com o que foi digitado. [inBook]:
/// a pessoa via o livro, e o painel abre no "No livro".
class OpenFindOptions extends SearchChoice {
  const OpenFindOptions(this.query, {this.inBook = false});
  final String query;
  final bool inBook;
}

/// Uma busca recente (B6): o texto volta ao campo e busca de novo; a janela
/// não fecha.
class UseSearch extends SearchChoice {
  const UseSearch(this.text);
  final String text;
}

/// "Limpar os recentes": a janela não fecha.
class ClearRecents extends SearchChoice {
  const ClearRecents();
}

/// Quantas ocorrências de cada capítulo a busca única mostra.
const paletteHitsPerChapter = 5;

/// Abre a busca. Devolve a escolha (já feita: o comando rodou, o cursor foi
/// à ocorrência), ou null se fechou sem escolher.
///
/// [searchBook]: a busca nos outros capítulos (só com um livro aberto).
/// [seed]: a seleção do documento, que entra no campo quando chega.
/// [recentSearches] e [recentCommands]: o que o campo vazio mostra (B6);
/// [onRecent] é chamado com o que a pessoa escolheu (e o texto do campo), e
/// [onClearRecents] com o "Limpar os recentes".
Future<SearchChoice?> showCommandPalette(
  BuildContext context,
  CommandRegistry commands, {
  DocumentController? doc,
  Future<BookSearchResult> Function(SearchQuery q)? searchBook,
  Future<String?>? seed,
  List<String> recentSearches = const [],
  List<String> recentCommands = const [],
  void Function(SearchChoice choice, String query)? onRecent,
  VoidCallback? onClearRecents,
  List<BookDocEntry> bookDocs = const [],
}) async {
  final choice = await showDialog<SearchChoice>(
    context: context,
    barrierColor: QuillTokens.of(context).colors.surface.withValues(alpha: 0),
    builder: (_) => CommandPalette(
      commands: commands,
      doc: doc,
      searchBook: searchBook,
      seed: seed,
      recentSearches: recentSearches,
      recentCommandIds: recentCommands,
      onRecent: onRecent,
      onClearRecents: onClearRecents,
      bookDocs: bookDocs,
    ),
  );
  doc?.endTextSearch();
  return choice;
}

/// Um item da lista: um título de seção (não se escolhe) ou uma escolha.
sealed class _Item {
  const _Item();
}

class _Header extends _Item {
  const _Header(this.text, [this.trailing]);
  final String text;
  final String? trailing;
}

class _Note extends _Item {
  const _Note(this.text);
  final String text;
}

class _Choice extends _Item {
  const _Choice(this.choice, {this.entry, this.chapter});
  final SearchChoice choice;
  final PaletteEntry? entry;

  /// O nome do capítulo de uma ocorrência do livro (o leitor de tela o diz).
  final String? chapter;
}

class CommandPalette extends StatefulWidget {
  const CommandPalette({
    super.key,
    required this.commands,
    this.doc,
    this.searchBook,
    this.seed,
    this.recentSearches = const [],
    this.recentCommandIds = const [],
    this.onRecent,
    this.onClearRecents,
    this.bookDocs = const [],
  });
  final CommandRegistry commands;

  /// Os documentos do livro, para o "Abrir" pelo nome (Etapa 13).
  final List<BookDocEntry> bookDocs;

  /// Com o campo vazio (B6): as buscas e os comandos (ids) recentes.
  final List<String> recentSearches;
  final List<String> recentCommandIds;
  final void Function(SearchChoice choice, String query)? onRecent;
  final VoidCallback? onClearRecents;

  /// Sem documento aberto, só os comandos.
  final DocumentController? doc;

  /// A busca nos outros capítulos; null: sem livro (sem "No livro").
  final Future<BookSearchResult> Function(SearchQuery q)? searchBook;

  /// A seleção do documento para o campo (M4).
  final Future<String?>? seed;

  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  final _query = TextEditingController();
  int _index = 0;

  /// Os recentes de agora: "Limpar" os esvazia sem fechar a janela.
  late List<String> _recentSearches = [...widget.recentSearches];
  late List<String> _recentIds = [...widget.recentCommandIds];

  /// A busca no texto espera uma pausa de 250 ms na digitação. [_asked] é a
  /// pergunta da última resposta; [_result], a resposta.
  Timer? _debounce;
  String _asked = '';
  bool _searching = false;
  TextSearchResult _result = TextSearchResult.empty;

  /// O livro: a pergunta da última resposta, a resposta e a pausa.
  late final _books = widget.searchBook == null
      ? null
      : BookSearchRunner(widget.searchBook!);
  Timer? _bookDebounce;
  String _bookAsked = '';
  BookSearchResult _bookResult = BookSearchResult.empty;

  bool get _textSearch => widget.doc?.isOpen ?? false;
  bool get _bookSearch => _textSearch && _books != null;

  @override
  void initState() {
    super.initState();
    // A seleção chega depois de a busca abrir: entra só se o campo ainda
    // está como abriu (vazio).
    widget.seed?.then((text) {
      if (!mounted || text == null || _query.text.isNotEmpty) return;
      _query.value = TextEditingValue(
        text: text,
        selection: TextSelection(baseOffset: 0, extentOffset: text.length),
      );
      _changed(text);
    });
  }

  void _changed(String q) {
    setState(() => _index = 0);
    _debounce?.cancel();
    _bookDebounce?.cancel();
    if (!_textSearch || q.trim().length < 2) {
      setState(() {
        _result = TextSearchResult.empty;
        _bookResult = BookSearchResult.empty;
        _searching = false;
        _asked = _bookAsked = q;
      });
      return;
    }
    if (_books case final books?) {
      // O livro lê todos os capítulos: espera mais pela digitação.
      _bookDebounce = Timer(const Duration(milliseconds: 500), () async {
        final r = await books.run(SearchQuery(q));
        // null: uma pergunta mais nova tomou o lugar desta.
        if (!mounted || r == null || _query.text != q) return;
        setState(() {
          _bookResult = r;
          _bookAsked = q;
        });
      });
    }
    setState(() => _searching = true);
    _debounce = Timer(const Duration(milliseconds: 250), () async {
      final r = await widget.doc!.searchText(SearchQuery(q));
      // Só a resposta da última pergunta vale.
      if (!mounted || _query.text != q) return;
      setState(() {
        _result = r;
        _asked = q;
        _searching = false;
      });
    });
  }

  List<_Item> _items(AppLocalizations l10n) {
    final q = _query.text;
    final commands = searchCommands(
      widget.commands,
      editorMenus(l10n, plugins: widget.commands.pluginCommandIds),
      q,
    );
    final text = _textSearch && q.trim().length >= 2;
    // Os comandos recentes com o menu deles (a lista toda só com o campo
    // vazio: é a mesma que já se monta abaixo).
    final byId = q.trim().isEmpty
        ? {for (final e in commands) e.command.id: e}
        : const <String, PaletteEntry>{};
    final recents = [
      for (final c in recentCommands(widget.commands, _recentIds)) ?byId[c.id],
    ];
    final shownRecents = _recentSearches.isNotEmpty || recents.isNotEmpty;
    // Com o campo vazio, os vizinhos no livro vêm antes dos comandos (D-119).
    final near = q.trim().isEmpty
        ? nearbyBookDocs(widget.bookDocs, widget.doc?.path)
        : const <BookDocEntry>[];
    return [
      if (q.trim().isEmpty && shownRecents) ...[
        if (_recentSearches.isNotEmpty) ...[
          _Header(l10n.searchRecentSearches),
          for (final s in _recentSearches) _Choice(UseSearch(s)),
        ],
        if (recents.isNotEmpty) ...[
          _Header(l10n.searchRecentCommands),
          for (final e in recents) _Choice(RunCommand(e.command.id), entry: e),
        ],
        const _Choice(ClearRecents()),
      ],
      if (near.isNotEmpty) ...[
        _Header(l10n.searchSectionBookDocs),
        for (final d in near) _Choice(OpenBookDoc(d)),
      ],
      if (q.trim().isEmpty && (shownRecents || near.isNotEmpty))
        _Header(l10n.searchSectionCommands),
      if (text) ...[
        _Header(
          _bookSearch ? l10n.findScopeChapter : l10n.searchSectionDocument,
          _asked == q && !_searching
              ? l10n.searchHitsCount(_result.total)
              : null,
        ),
        if (_searching || _asked != q)
          _Note(l10n.searchSearching)
        else if (_result.hits.isEmpty)
          _Note(l10n.searchNoHits)
        else ...[
          for (final h in _result.hits) _Choice(GoToHit(h)),
          if (_result.total > _result.hits.length)
            _Note(l10n.searchMoreHits(_result.total - _result.hits.length)),
        ],
      ],
      if (text && _bookSearch) ..._bookItems(l10n, q),
      if (text) ..._docItems(l10n, q),
      if (commands.isNotEmpty) ...[
        if (text) _Header(l10n.searchSectionCommands),
        for (final e in commands) _Choice(RunCommand(e.command.id), entry: e),
      ],
      if (text) _Choice(OpenFindOptions(q, inBook: _bookSearch)),
    ];
  }

  /// "Documentos do livro": os que têm [q] no nome (Etapa 13).
  List<_Item> _docItems(AppLocalizations l10n, String q) {
    final found = matchBookDocs(widget.bookDocs, q);
    if (found.isEmpty) return const [];
    return [
      _Header(l10n.searchSectionBookDocs),
      for (final d in found) _Choice(OpenBookDoc(d)),
    ];
  }

  /// "No livro": cada capítulo com o nome e quantas há, até
  /// [paletteHitsPerChapter] ocorrências e, se passou, quantas faltam.
  List<_Item> _bookItems(AppLocalizations l10n, String q) {
    final r = _bookResult;
    final done = _bookAsked == q;
    return [
      _Header(
        l10n.findScopeBook,
        done && !r.failed && !r.badPattern
            ? l10n.bookHitsCount(r.total, r.chapters.length)
            : null,
      ),
      if (!done)
        _Note(l10n.searchBookSearching)
      else if (r.failed)
        _Note(l10n.bookSearchFailed)
      else if (r.chapters.isEmpty)
        _Note(r.badPattern ? l10n.findBadRegex : l10n.searchNoHits)
      else
        for (final c in r.chapters) ...[
          _Header(c.title, '${c.total}'),
          for (final h in c.hits.take(paletteHitsPerChapter))
            _Choice(GoToBookHit(c.id, h), chapter: c.title),
          if (c.total > paletteHitsPerChapter)
            _Note(
              l10n.searchBookMore(c.total - paletteHitsPerChapter, c.title),
            ),
        ],
    ];
  }

  void _pick(SearchChoice c) {
    switch (c) {
      case UseSearch(:final text):
        // Volta ao campo e busca; a janela fica aberta.
        _query.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        _changed(text);
        return;
      case ClearRecents():
        widget.onClearRecents?.call();
        setState(() {
          _recentSearches = [];
          _recentIds = [];
        });
        return;
      default:
        break;
    }
    // Só o que a pessoa escolheu vira recente (não cada tecla).
    widget.onRecent?.call(c, _query.text);
    Navigator.of(context).pop(c);
    // Depois de fechar: o comando pode abrir outra tela.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      switch (c) {
        case RunCommand(:final id):
          widget.commands.run(id);
        case GoToHit(:final hit):
          widget.doc?.goToHit(hit);
        case OpenFindOptions() ||
            OpenBookDoc() ||
            GoToBookHit() ||
            UseSearch() ||
            ClearRecents():
          break; // quem abriu a busca abre o painel, ou o capítulo
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _bookDebounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final items = _items(l10n);
    final choices = [
      for (final (i, it) in items.indexed)
        if (it is _Choice) i,
    ];
    _index = choices.isEmpty ? 0 : _index.clamp(0, choices.length - 1);
    final selected = choices.isEmpty ? -1 : choices[_index];
    return Align(
      alignment: const Alignment(0, -0.7),
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: 640,
          constraints: const BoxConstraints(maxHeight: 520),
          decoration: BoxDecoration(
            color: t.colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(t.radius.panel),
            border: Border.all(color: t.colors.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: t.colors.onSurface.withValues(alpha: 0.18),
                blurRadius: 24,
              ),
            ],
          ),
          padding: EdgeInsets.all(t.space.md),
          child: Focus(
            onKeyEvent: (_, e) {
              if (e is KeyUpEvent || choices.isEmpty) {
                return KeyEventResult.ignored;
              }
              if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
                setState(() => _index = (_index + 1) % choices.length);
                return KeyEventResult.handled;
              }
              if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
                setState(() => _index = (_index - 1) % choices.length);
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                WTextField(
                  label: l10n.searchCommands,
                  hint: l10n.paletteHint,
                  controller: _query,
                  autofocus: true,
                  onChanged: _changed,
                  onSubmitted: (_) {
                    if (selected >= 0) {
                      _pick((items[selected] as _Choice).choice);
                    }
                  },
                ),
                SizedBox(height: t.space.sm),
                if (items.isEmpty)
                  Padding(
                    padding: EdgeInsets.all(t.space.md),
                    child: WLabel(l10n.paletteEmpty, tone: WLabelTone.muted),
                  )
                else
                  Flexible(
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (context, i) => switch (items[i]) {
                        _Header(:final text, :final trailing) => Padding(
                          padding: EdgeInsets.fromLTRB(
                            t.space.md,
                            t.space.md,
                            t.space.md,
                            t.space.xs,
                          ),
                          child: Semantics(
                            header: true,
                            child: Row(
                              children: [
                                Expanded(
                                  child: WLabel(text, role: WLabelRole.group),
                                ),
                                if (trailing != null)
                                  WLabel(trailing, role: WLabelRole.meta),
                              ],
                            ),
                          ),
                        ),
                        _Note(:final text) => Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: t.space.md,
                            vertical: t.space.sm,
                          ),
                          child: Semantics(
                            liveRegion: true,
                            child: WLabel(text, tone: WLabelTone.muted),
                          ),
                        ),
                        _Choice(:final choice, :final entry, :final chapter) =>
                          _Row(
                            selected: i == selected,
                            onTap: () => _pick(choice),
                            child: switch (choice) {
                              RunCommand(:final id) => _CommandRow(
                                entry: entry!,
                                shortcut: widget.commands.shortcutLabelOf(id),
                              ),
                              GoToHit(:final hit) => _HitRow(hit: hit),
                              GoToBookHit(:final hit) => _HitRow(
                                hit: hit,
                                chapter: chapter,
                              ),
                              UseSearch(:final text) => _RecentRow(text: text),
                              OpenBookDoc(:final doc) => _IconRow(
                                icon: switch (doc.kind) {
                                  BookDocKind.chapter =>
                                    Symbols.description_rounded,
                                  BookDocKind.draft =>
                                    Symbols.edit_note_rounded,
                                  BookDocKind.reference =>
                                    Symbols.auto_stories_rounded,
                                  BookDocKind.note => Symbols.person_rounded,
                                },
                                label: bookDocTitle(l10n, (
                                  kind: doc.kind,
                                  id: doc.id,
                                  title: doc.title,
                                ))!,
                              ),
                              ClearRecents() => _IconRow(
                                icon: Symbols.delete_sweep_rounded,
                                label: l10n.searchClearRecents,
                              ),
                              OpenFindOptions() => _IconRow(
                                icon: Symbols.find_replace_rounded,
                                label: l10n.searchFindOptions,
                                shortcut: widget.commands.shortcutLabelOf(
                                  ViewCommandIds.replace,
                                ),
                              ),
                            },
                          ),
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uma linha escolhível: marcada pelas setas, clicável.
class _Row extends StatelessWidget {
  const _Row({
    required this.selected,
    required this.onTap,
    required this.child,
  });
  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return MouseRegion(
      cursor: cursorFor(enabled: true),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: t.density.control),
          decoration: BoxDecoration(
            color: selected ? t.colors.secondaryContainer : null,
            borderRadius: BorderRadius.circular(t.radius.control),
          ),
          padding: EdgeInsets.symmetric(
            horizontal: t.space.md,
            vertical: t.space.sm,
          ),
          child: selected ? OnAccent(child: child) : child,
        ),
      ),
    );
  }
}

class _CommandRow extends StatelessWidget {
  const _CommandRow({required this.entry, required this.shortcut});
  final PaletteEntry entry;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final c = entry.command;
    return Semantics(
      button: true,
      label: c.label,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(
              c.icon,
              size: t.density.icon - 2,
              color: OnAccent.ink(context, t.colors.onSurface),
            ),
            SizedBox(width: t.space.md),
            Expanded(child: WLabel(c.label)),
            if (entry.menu case final m?) ...[
              WLabel(m, role: WLabelRole.meta),
              SizedBox(width: t.space.md),
            ],
            if (shortcut case final s?) WLabel(s, role: WLabelRole.meta),
          ],
        ),
      ),
    );
  }
}

/// Uma ocorrência: o trecho com o achado em negrito, e a página.
class _HitRow extends StatelessWidget {
  const _HitRow({required this.hit, this.chapter});
  final TextHit hit;

  /// O capítulo de uma ocorrência do livro: o leitor de tela o diz.
  final String? chapter;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final style = t.font.body.copyWith(
      color: OnAccent.ink(context, t.colors.onSurface),
      fontFamily: t.font.family,
    );
    final text = '${hit.before}${hit.match}${hit.after}';
    return Semantics(
      button: true,
      label: chapter == null
          ? l10n.searchHitLabel(text.trim(), hit.page)
          : l10n.bookHitLabel(text.trim(), chapter!, hit.page),
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(
              Symbols.description_rounded,
              size: t.density.icon - 2,
              color: OnAccent.ink(context, t.colors.onSurfaceVariant),
            ),
            SizedBox(width: t.space.md),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: style,
                  children: [
                    TextSpan(text: hit.before.isEmpty ? '' : '…${hit.before}'),
                    TextSpan(
                      text: hit.match,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: hit.after.isEmpty ? '' : '${hit.after}…'),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: t.space.md),
            WLabel(l10n.searchPage(hit.page), role: WLabelRole.meta),
          ],
        ),
      ),
    );
  }
}

/// Uma busca recente: o texto, com o ícone do relógio.
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).searchRecentLabel(text),
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(
              Symbols.history_rounded,
              size: t.density.icon - 2,
              color: OnAccent.ink(context, t.colors.onSurfaceVariant),
            ),
            SizedBox(width: t.space.md),
            Expanded(child: WLabel(text)),
          ],
        ),
      ),
    );
  }
}

class _IconRow extends StatelessWidget {
  const _IconRow({required this.icon, required this.label, this.shortcut});
  final IconData icon;
  final String label;
  final String? shortcut;

  @override
  Widget build(BuildContext context) {
    final t = QuillTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      child: ExcludeSemantics(
        child: Row(
          children: [
            Icon(
              icon,
              size: t.density.icon - 2,
              color: OnAccent.ink(context, t.colors.onSurface),
            ),
            SizedBox(width: t.space.md),
            Expanded(child: WLabel(label)),
            if (shortcut case final s?) WLabel(s, role: WLabelRole.meta),
          ],
        ),
      ),
    );
  }
}
