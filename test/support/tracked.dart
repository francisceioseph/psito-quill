/// Um texto com alterações da Revisão, como o motor o grava no `content.xml`.
/// Os testes do telefone também o usam.
class Tracked {
  final _regions = StringBuffer();
  var _n = 0;

  String _region(String kind, String why, String who, String at, String inner) {
    final id = 'ct${++_n}';
    _regions.write(
      '<text:changed-region xml:id="$id" text:id="$id"><text:$kind>'
      '<office:change-info><dc:creator>$who</dc:creator><dc:date>$at</dc:date>'
      '${why.isEmpty ? '' : '<text:p>$why</text:p>'}</office:change-info>'
      '$inner</text:$kind></text:changed-region>',
    );
    return id;
  }

  String del(
    String text, {
    String why = '',
    String who = _ai,
    String at = _at,
  }) =>
      '<text:change text:change-id="${_region('deletion', why, who, at, '<text:p>$text</text:p>')}"/>';

  String ins(
    String text, {
    String why = '',
    String who = _ai,
    String at = _at,
  }) {
    final id = _region('insertion', why, who, at, '');
    return '<text:change-start text:change-id="$id"/>$text'
        '<text:change-end text:change-id="$id"/>';
  }

  /// O corpo com o cabeçalho das alterações; [body] já se montou.
  String around(String body) =>
      '<text:tracked-changes>$_regions</text:tracked-changes>$body';

  static const _ai = 'IA (Claude)', _at = '2026-12-29T21:57:00';
}
