// Uma aba de documento (D-054): o que o DocumentController guarda de um
// documento enquanto outro está na tela.
//
// Memento: o controlador copia os campos dele para cá ao trocar de aba e de
// volta ao voltar. A aba da tela não usa estes campos: os de verdade estão no
// controlador (DocumentController.tabPath e tabModified leem os dois).
import 'dart:ui' show Offset, Rect, Size;

import '../kit/quill_kit.dart';
import 'fodt.dart';
import 'outside_change.dart' show DiskStamp;
import 'recovery.dart';

/// O estado de um documento, na ordem em que o controlador o lê.
enum DocStatus { none, opening, open, failed }

class DocTab {
  DocTab(this.serial);

  /// Único na sessão: a chave do widget da aba.
  final int serial;

  /// O número do documento no motor; null enquanto abre ou depois que o
  /// limite o fechou (a aba guarda só o caminho, o zoom e a rolagem).
  int? engineId;

  /// O arquivo como estava quando o motor o leu ou gravou (D-152). Vale
  /// também para a aba da tela, como o [engineId].
  DiskStamp? disk;

  /// Quando foi a aba da tela pela última vez (para o limite).
  int lastUsed = 0;

  DocStatus status = DocStatus.opening;
  String? path, openingPath, lockOwner;

  /// Um instantâneo aberto só para ver (D-081): o nome dele, para a aba.
  String? viewing;

  /// O serial da aba de onde o instantâneo abriu (D-081, B5): fechar o
  /// instantâneo volta para ela, onde quer que ela esteja na fileira agora.
  int? origin;
  bool readOnly = false;
  Size documentSize = Size.zero;
  Rect cursor = Rect.zero;
  bool cursorVisible = false;
  List<Rect> selection = const [];
  Map<String, String> commandStates = const {};
  RulerInfo? ruler;
  List<String> paragraphStyles = const [], characterStyles = const [];
  Rect? graphic;
  bool inTable = false;
  double zoom = 1.0;
  int viewColumns = 1;
  bool bookMode = false;
  FodtSnapshot snapshot = FodtSnapshot.empty;
  bool editedSinceCopy = false;

  /// Uma macro do Quill com desfazer (a cena nova, D-079) passou por esta
  /// aba: o motor diz "nada a desfazer" para o grupo dela (a 24.2 o trata
  /// como de outra vista), então o Desfazer fica ligado. Um Ctrl+Z a mais
  /// não faz nada.
  bool macroUndo = false;

  /// Mudou desde a última cópia de recuperação (D-073).
  bool recoveryDirty = false;

  /// A cópia recuperada que esta aba abriu: sem arquivo, e modificada até
  /// ser salva.
  RecoveryEntry? recovered;

  /// Aberto de um modelo (D-093): o arquivo é uma cópia temporária, e o
  /// documento fica sem arquivo (salvar pede o nome).
  bool asNew = false;

  /// O esquema de papel que o documento tem no motor: o `.uno:ChangeTheme`
  /// vale por documento (D-054, emenda). Null até o primeiro.
  String? paperScheme;

  /// A rolagem da página (pixels lógicos), que a vista devolve ao voltar.
  Offset scroll = Offset.zero;

  bool get modified =>
      commandStates['.uno:ModifiedStatus'] == 'true' || recovered != null;
}
