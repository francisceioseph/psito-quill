// A área de transferência do sistema, como porta (Ports & Adapters, D-099).
//
// Quando o Quill copia, o plugin passa a ser o dono da área (o GtkClipboard),
// com o HTML e o texto da seleção. Ao colar, quem decide é o dono, não o
// texto: copiar "Capítulo 1" no Quill e depois o mesmo texto em negrito num
// navegador cola o do navegador (o defeito 1 do D-098).
import 'dart:async';
import 'dart:collection';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;

import '../kit/quill_kit.dart';

/// A área do sistema, de que o plugin é o dono quando o Quill copia.
abstract interface class SystemClipboard {
  /// Põe a seleção do documento ativo na área do sistema, com o HTML e o
  /// texto. Vai na fila do motor: um colar logo depois lê esta cópia.
  void copySelection();

  /// Põe um [text] na área do sistema (o "Copiar o caminho" da aba). Quem
  /// escreve vira o dono: o próximo colar lê este texto, como de outro
  /// programa ([ForeignText]), e não a última cópia do Quill.
  void copyText(String text);

  /// O que está na área. Com [rich], o formato mais rico que o motor cola.
  /// Com [html], a cópia do próprio Quill traz o HTML dela (D-151).
  Future<ClipboardContent> read({required bool rich, bool html = false});

  /// Solta a escuta do motor; as leituras que esperam respondem vazio.
  void dispose();
}

/// O que a área tinha na hora de colar.
sealed class ClipboardContent {
  const ClipboardContent();
}

/// O Quill é o dono: a seleção guardada pela macro Copiar. [text] pode vir
/// vazio (só uma imagem selecionada).
class QuillCopy extends ClipboardContent {
  const QuillCopy(this.text, {this.html});
  final String text;

  /// O HTML da cópia, no lugar do [text], quando a leitura o pediu.
  final String? html;
}

/// Outro programa é o dono e ofereceu um formato rico ([mime]: `text/html`
/// ou `text/rtf`).
class ForeignRich extends ClipboardContent {
  const ForeignRich(this.mime, this.data);
  final String mime;
  final String data;
}

/// Outro programa é o dono e ofereceu só texto.
class ForeignText extends ClipboardContent {
  const ForeignText(this.text);
  final String text;
}

/// Ninguém é o dono, ou nada que se cole.
class EmptyClipboard extends ClipboardContent {
  const EmptyClipboard();
}

/// O conteúdo que uma resposta do plugin representa (a regra, pura).
ClipboardContent clipboardContentOf(ClipboardRead read) =>
    switch (read.origin) {
      ClipboardOrigin.quill when read.mime == 'text/html' => QuillCopy(
        '',
        html: read.data,
      ),
      ClipboardOrigin.quill => QuillCopy(read.data),
      ClipboardOrigin.foreign when read.data.isEmpty => const EmptyClipboard(),
      ClipboardOrigin.foreign when read.mime.startsWith('text/plain') =>
        ForeignText(read.data),
      ClipboardOrigin.foreign => ForeignRich(read.mime, read.data),
      ClipboardOrigin.empty => const EmptyClipboard(),
    };

/// O adaptador do app: a área do sistema pelo plugin (D-099), no molde do
/// `KitFileDialogs` (D-096).
///
/// As respostas não dizem a que pedido respondem: o plugin responde na
/// ordem dos pedidos (a fila do kit e a do g_idle são FIFO), exatamente uma
/// por pedido aceito. Então os pedidos esperam numa fila, e cada resposta
/// vai ao mais antigo. Um `firstWhere` daria a mesma resposta a dois colares
/// seguidos.
class KitSystemClipboard implements SystemClipboard {
  KitSystemClipboard(this.kit, {this.timeout = const Duration(seconds: 2)}) {
    _sub = kit.events.listen((e) {
      if (e is ClipboardRead) _answer(e);
    }, onDone: _answerAllEmpty);
  }

  final QuillKit kit;

  /// Quanto um colar espera o dono da área. Um programa travado não pode
  /// travar o colar: depois disso, a área conta como vazia.
  final Duration timeout;
  late final StreamSubscription<KitEvent> _sub;
  final _waiting = Queue<_PendingRead>();

  @override
  void copySelection() => kit.copySelectionToSystem();

  @override
  void copyText(String text) =>
      unawaited(Clipboard.setData(ClipboardData(text: text)));

  @override
  Future<ClipboardContent> read({required bool rich, bool html = false}) {
    final pending = _PendingRead();
    // Na fila antes de pedir: o kit falso responde na hora.
    _waiting.add(pending);
    if (!kit.readSystemClipboard(rich: rich, html: html)) {
      _waiting.remove(pending);
      return Future.value(const EmptyClipboard());
    }
    if (!pending.answer.isCompleted) {
      // O pedido que passou do tempo responde vazio, mas fica na fila: a
      // resposta atrasada é dele, não do pedido seguinte.
      pending.timer = Timer(
        timeout,
        () => pending.finish(const EmptyClipboard()),
      );
    }
    return pending.answer.future;
  }

  void _answer(ClipboardRead read) {
    if (_waiting.isEmpty) return;
    _waiting.removeFirst().finish(clipboardContentOf(read));
  }

  /// Nenhuma leitura fica sem resposta: o motor desligado não vai mais
  /// responder às que esperam.
  void _answerAllEmpty() {
    while (_waiting.isNotEmpty) {
      _waiting.removeFirst().finish(const EmptyClipboard());
    }
  }

  @override
  void dispose() {
    unawaited(_sub.cancel());
    _answerAllEmpty();
  }
}

class _PendingRead {
  final answer = Completer<ClipboardContent>();
  Timer? timer;

  void finish(ClipboardContent content) {
    timer?.cancel();
    if (!answer.isCompleted) answer.complete(content);
  }
}

/// Para os testes que não podem tocar a área de verdade (a integração do
/// motor, que roda na sessão do Francisco): o dono simulado. Copiar faz do
/// Quill o dono, com [quillText]; [setForeign] simula outro programa.
class MemoryClipboard implements SystemClipboard {
  ClipboardContent content = const EmptyClipboard();

  /// O texto que a cópia do Quill teria (a seleção do motor).
  String quillText = '';

  @override
  void copySelection() => content = QuillCopy(quillText);

  void setForeign(ClipboardContent foreign) => content = foreign;

  @override
  void copyText(String text) => content = ForeignText(text);

  @override
  Future<ClipboardContent> read({
    required bool rich,
    bool html = false,
  }) async =>
      !rich && content is ForeignRich ? const EmptyClipboard() : content;

  @override
  void dispose() {}
}
