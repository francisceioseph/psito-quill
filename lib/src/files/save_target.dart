// As regras do nome de "Salvar como" (C2, D-096), em funções puras: a
// janela do plugin e a do file_selector passam por aqui, e os testes também.
import 'file_dialogs.dart';

/// O caminho final de "Salvar como": a extensão conhecida do nome vale (é o
/// que a pessoa vê); sem extensão, ou com uma desconhecida, entra a do filtro
/// escolhido, ou a sugerida.
String resolveSavePath(
  String picked, {
  DocFormat? filter,
  required DocFormat suggested,
}) => DocFormat.ofPath(picked) != null
    ? picked
    : '$picked.${(filter ?? suggested).extension}';

/// Salvar em [path] perde o que só o ODT guarda (as marcas do Quill, os
/// campos, as cenas): o Ctrl+S avisa uma vez.
bool isForeignFormat(String path) => DocFormat.ofPath(path) != DocFormat.odt;

/// O nome de arquivo [name] com a extensão de [format] no lugar da dele
/// (`a.docx` → `a.odt`).
String nameWithFormat(String name, DocFormat format) {
  final dot = name.lastIndexOf('.');
  final base = dot >= 0 ? name.substring(0, dot) : name;
  return '$base.${format.extension}';
}

/// O nome curto do formato de [path], para o aviso: a extensão em maiúsculas
/// (`DOCX`, `RTF`).
String formatNameOf(String path) {
  final name = path.substring(path.lastIndexOf('/') + 1);
  final dot = name.lastIndexOf('.');
  return dot > 0 ? name.substring(dot + 1).toUpperCase() : name;
}
