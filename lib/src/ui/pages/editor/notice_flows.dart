// Os avisos na página (D-168): liga o centro ao documento (o que não abriu, o
// que não salvou, o que a barra de status disse), ao livro e ao painel.
import '../../../../l10n/gen/app_localizations.dart';
import '../../../document/document_controller.dart';
import '../../../document/workspace.dart';
import '../../../notices/notice_center.dart';
import '../../../settings/settings.dart';
import 'flow_scope.dart';
import 'panels_controller.dart';

class NoticeFlows {
  NoticeFlows({
    required this.workspace,
    required this.settings,
    required this.scope,
    required this.panels,
    required this.documentName,
  });

  final Workspace workspace;
  final Settings settings;
  final FlowScope scope;
  final PanelsController panels;
  final String Function(AppLocalizations l10n) documentName;

  NoticeCenter get center => scope.notices;
  DocumentController get _doc => workspace.doc;
  DocMessage? _seen;
  String? _book;

  void start() {
    _seen = _doc.message;
    _book = workspace.book.dir;
    _doc.addListener(_onDoc);
    workspace.book.addListener(_onBook);
    settings.addListener(_onView);
    panels.addListener(_onPanels);
  }

  void dispose() {
    _doc.removeListener(_onDoc);
    workspace.book.removeListener(_onBook);
    settings.removeListener(_onView);
    panels.removeListener(_onPanels);
    center.dispose();
  }

  void _onPanels() => center.open = panels.notices;

  /// O zen e a Leitura não têm onde mostrar o painel: ele fecha, senão uma
  /// falha ficaria só nele, sem ninguém ver.
  void _onView() {
    if (panels.notices && (settings.zen || _doc.reading)) {
      panels.toggleNotices();
    }
  }

  void _onBook() {
    if (workspace.book.dir == _book) return;
    _book = workspace.book.dir;
    center.dropActions();
  }

  static String _saving(String? path) => 'salvar:$path';

  void _onDoc() {
    _onView();
    final m = _doc.message;
    if (m == null || identical(m, _seen) || !scope.mounted()) return;
    _seen = m;
    final l10n = AppLocalizations.of(scope.context());
    final bar = settings.statusBar;
    switch (m) {
      // "Salvo" a cada Ctrl+S é só da barra de status.
      case SavedMessage(:final path):
        center.resolve(_saving(path));
      case ErrorMessage(:final detail):
        final engine = _doc.kitStatus == KitStatus.failed;
        center.post(
          engine
              ? l10n.statusEngineFailed(detail)
              : l10n.noticeSaveFailed(documentName(l10n), detail),
          problem: true,
          spoken: bar,
          key: engine ? null : _saving(_doc.path),
        );
      case OpenFailedMessage(:final path, :final detail):
        center.post(
          l10n.statusOpenFailed(
            path.isEmpty ? l10n.untitled : path.split('/').last,
            detail,
          ),
          problem: true,
          spoken: bar,
        );
      // A barra de status já diz; sem ela, o aviso vai para o canto.
      case NoticeMessage(:final text, :final failed):
        center.post(text, problem: failed, show: failed || !bar, spoken: bar);
    }
  }
}
