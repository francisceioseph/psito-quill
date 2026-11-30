// A porta das janelas de abrir e salvar (Ports & Adapters): o app usa a
// janela de salvar do plugin (KitFileDialogs, D-096) por cima do
// file_selector (o seletor do GTK), e os testes um falso.
import 'package:file_selector/file_selector.dart';

import '../kit/quill_kit.dart';
import 'save_target.dart';

/// Os formatos que o Quill abre e salva na Fase 1.
enum DocFormat {
  odt('odt', 'application/vnd.oasis.opendocument.text'),
  docx(
    'docx',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  );

  const DocFormat(this.extension, this.mime);
  final String extension, mime;

  static DocFormat? ofPath(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0) return null;
    final ext = path.substring(dot + 1).toLowerCase();
    for (final f in values) {
      if (f.extension == ext) return f;
    }
    return null;
  }
}

/// Os textos da janela de salvar do plugin, que o GTK não traduz sozinho
/// fora do file_selector (vêm da l10n).
class SaveDialogText {
  const SaveDialogText({
    required this.title,
    required this.accept,
    required this.cancel,
  });
  final String title, accept, cancel;
}

abstract interface class FileDialogs {
  /// O caminho escolhido, ou null se cancelou.
  Future<String?> pickOpen({required String label});

  /// Uma imagem para inserir, ou null.
  Future<String?> pickImage({required String label});

  /// Uma pasta (onde criar um livro, ou um livro para abrir), ou null.
  Future<String?> pickDirectory({
    required String label,
    String? initialDirectory,
  });

  /// Um manuscrito para importar como livro (DOCX ou ODT), ou null.
  Future<String?> pickManuscript({required String label});

  /// O caminho escolhido (já com a extensão do formato), ou null.
  Future<String?> pickSave({
    required String suggestedName,
    String? initialDirectory,
    required Map<DocFormat, String> labels,
    required SaveDialogText text,
  });

  /// Onde gravar o PDF exportado (já com o `.pdf`), ou null (D-076).
  Future<String?> pickExportPdf({
    required String suggestedName,
    String? initialDirectory,
    required String label,
  });

  /// Onde gravar um arquivo exportado de [extension] (o livro compilado,
  /// D-086); a extensão entra se faltar.
  Future<String?> pickExport({
    required String suggestedName,
    String? initialDirectory,
    required String label,
    required String extension,
    required String mime,
  });
}

class SystemFileDialogs implements FileDialogs {
  const SystemFileDialogs();

  @override
  Future<String?> pickOpen({required String label}) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: label,
          extensions: [for (final f in DocFormat.values) f.extension],
        ),
      ],
    );
    return file?.path;
  }

  /// As imagens que o LibreOffice insere.
  static const imageExtensions = [
    'png',
    'jpg',
    'jpeg',
    'gif',
    'svg',
    'webp',
    'bmp',
    'tif',
    'tiff',
  ];

  @override
  Future<String?> pickImage({required String label}) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: imageExtensions),
      ],
    );
    return file?.path;
  }

  @override
  Future<String?> pickDirectory({
    required String label,
    String? initialDirectory,
  }) => getDirectoryPath(
    confirmButtonText: label,
    initialDirectory: initialDirectory,
  );

  @override
  Future<String?> pickManuscript({required String label}) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: label,
          extensions: [for (final f in DocFormat.values) f.extension],
        ),
      ],
    );
    return file?.path;
  }

  @override
  Future<String?> pickExportPdf({
    required String suggestedName,
    String? initialDirectory,
    required String label,
  }) => pickExport(
    suggestedName: suggestedName,
    initialDirectory: initialDirectory,
    label: label,
    extension: 'pdf',
    mime: 'application/pdf',
  );

  @override
  Future<String?> pickExport({
    required String suggestedName,
    String? initialDirectory,
    required String label,
    required String extension,
    required String mime,
  }) async {
    final location = await getSaveLocation(
      acceptedTypeGroups: [
        XTypeGroup(label: label, extensions: [extension], mimeTypes: [mime]),
      ],
      suggestedName: suggestedName,
      initialDirectory: initialDirectory,
    );
    if (location == null) return null;
    final path = location.path;
    return path.toLowerCase().endsWith('.$extension')
        ? path
        : '$path.$extension';
  }

  @override
  Future<String?> pickSave({
    required String suggestedName,
    String? initialDirectory,
    required Map<DocFormat, String> labels,
    required SaveDialogText text,
  }) async {
    final groups = [
      for (final f in DocFormat.values)
        XTypeGroup(
          label: labels[f],
          extensions: [f.extension],
          mimeTypes: [f.mime],
        ),
    ];
    final location = await getSaveLocation(
      acceptedTypeGroups: groups,
      suggestedName: suggestedName,
      initialDirectory: initialDirectory,
    );
    if (location == null) return null;
    // O file_selector_linux não devolve o filtro escolhido
    // (flutter/flutter#107093): vale o nome, ou a extensão sugerida.
    return resolveSavePath(
      location.path,
      suggested: DocFormat.ofPath(suggestedName) ?? DocFormat.odt,
    );
  }
}

/// Decorator do [fallback]: o "Salvar como" vai pela janela do plugin
/// (D-096), que devolve o filtro escolhido e troca a extensão no campo
/// quando ele muda; o resto vai ao [fallback] (o file_selector). Uma janela
/// de cada vez: uma segunda chamada com uma aberta devolve null.
class KitFileDialogs implements FileDialogs {
  KitFileDialogs(this.kit, {required this.fallback});

  final QuillKit kit;
  final FileDialogs fallback;
  bool _picking = false;

  @override
  Future<String?> pickSave({
    required String suggestedName,
    String? initialDirectory,
    required Map<DocFormat, String> labels,
    required SaveDialogText text,
  }) async {
    if (_picking) return null;
    _picking = true;
    try {
      // Ouve antes de pedir: o kit falso responde na hora.
      final answer = kit.events
          .firstWhere((e) => e is SavePathPicked)
          .then((e) => e as SavePathPicked);
      kit.pickSavePath(
        title: text.title,
        folder: initialDirectory,
        name: suggestedName,
        filters: [
          for (final f in DocFormat.values)
            (labels[f] ?? f.extension, f.extension),
        ],
        accept: text.accept,
        cancel: text.cancel,
      );
      final picked = await answer;
      final path = picked.path;
      if (path == null) return null;
      final i = picked.filterIndex;
      return resolveSavePath(
        path,
        filter: i >= 0 && i < DocFormat.values.length
            ? DocFormat.values[i]
            : null,
        suggested: DocFormat.ofPath(suggestedName) ?? DocFormat.odt,
      );
    } finally {
      _picking = false;
    }
  }

  @override
  Future<String?> pickOpen({required String label}) =>
      fallback.pickOpen(label: label);

  @override
  Future<String?> pickImage({required String label}) =>
      fallback.pickImage(label: label);

  @override
  Future<String?> pickDirectory({
    required String label,
    String? initialDirectory,
  }) =>
      fallback.pickDirectory(label: label, initialDirectory: initialDirectory);

  @override
  Future<String?> pickManuscript({required String label}) =>
      fallback.pickManuscript(label: label);

  @override
  Future<String?> pickExportPdf({
    required String suggestedName,
    String? initialDirectory,
    required String label,
  }) => fallback.pickExportPdf(
    suggestedName: suggestedName,
    initialDirectory: initialDirectory,
    label: label,
  );

  @override
  Future<String?> pickExport({
    required String suggestedName,
    String? initialDirectory,
    required String label,
    required String extension,
    required String mime,
  }) => fallback.pickExport(
    suggestedName: suggestedName,
    initialDirectory: initialDirectory,
    label: label,
    extension: extension,
    mime: mime,
  );
}
