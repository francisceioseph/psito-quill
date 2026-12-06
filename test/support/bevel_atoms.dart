// Os átomos e as moléculas que desenham bisel, e a conta dos pixels com as
// cores claras do 97 (C9.4). Usados pelo inventário e pelo cenário.
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:psito_quill/src/ui/atoms/w_button.dart';
import 'package:psito_quill/src/ui/atoms/w_checkbox.dart';
import 'package:psito_quill/src/ui/atoms/w_color_swatch.dart';
import 'package:psito_quill/src/ui/atoms/w_dropdown.dart';
import 'package:psito_quill/src/ui/atoms/w_segmented.dart';
import 'package:psito_quill/src/ui/atoms/w_slider.dart';
import 'package:psito_quill/src/ui/atoms/w_switch.dart';
import 'package:psito_quill/src/ui/atoms/w_text_field.dart';
import 'package:psito_quill/src/ui/molecules/inspector_section.dart';
import 'package:psito_quill/src/ui/molecules/side_panel.dart';
import 'package:psito_quill/src/ui/molecules/style_card.dart';

import '../widget/helpers.dart';

import 'package:psito_quill/src/ui/tokens/tokens.dart';

Map<String, Widget> bevelAtoms() => <String, Widget>{
  'WButton': WButton(icon: Symbols.abc_rounded, label: 'a', onPressed: () {}),
  'WBigButton': WBigButton(
    icon: Symbols.abc_rounded,
    label: 'Colar',
    onPressed: () {},
  ),
  'WTextButton': WTextButton(label: 'Abrir', onPressed: () {}),
  'WTextButton escolhido': WTextButton(
    label: 'Abrir',
    selected: true,
    onPressed: () {},
  ),
  'WToggle ligado': WToggle(
    icon: Symbols.abc_rounded,
    label: 'n',
    value: true,
    onPressed: () {},
  ),
  'WSwitch': WSwitch(value: false, label: 'chave', onChanged: (_) {}),
  'WSwitch ligado': WSwitch(value: true, label: 'chave', onChanged: (_) {}),
  'WCheckbox': WCheckbox(value: false, label: 'caixa', onChanged: (_) {}),
  'WCheckbox marcada': WCheckbox(
    value: true,
    label: 'caixa',
    onChanged: (_) {},
  ),
  'WTextField': const WTextField(label: 'campo', width: 160),
  'WDropdown': WDropdown<int>(
    label: 'lista',
    text: 'um',
    items: const [WDropdownItem(1, 'um')],
    onSelected: (_) {},
  ),
  'WSegmented': WSegmented<int>(
    label: 'grupo',
    segments: const [WSegment(1, 'um'), WSegment(2, 'dois')],
    selected: 1,
    onChanged: (_) {},
  ),
  'WSlider': WSlider(
    label: 'zoom',
    value: 1,
    min: 0,
    max: 2,
    onChanged: (_) {},
  ),
  'WColorSwatch': WColorSwatch(
    rgb: 0x336699,
    label: 'cor',
    selected: true,
    onPressed: () {},
  ),
  'SidePanel': SizedBox(
    width: 240,
    height: 160,
    child: SidePanel(
      title: 'Painel',
      closeLabel: 'Fechar',
      onClose: () {},
      child: const SizedBox(),
    ),
  ),
  'InspectorSection': const SizedBox(
    width: 240,
    child: InspectorSection(title: 'Seção', children: [Text('x')]),
  ),
  'StyleCard': StyleCard(
    name: 'Corpo',
    sample: const StyleSample(text: 'Era'),
    semanticLabel: 'Corpo',
    selected: false,
    onPressed: () {},
  ),
};

typedef ClassicWhites = ({int white, int silver, int total});

/// Monta [atom] no tema [tokens] e conta os pixels #FFFFFF e #C0C0C0.
Future<ClassicWhites> classicWhitesOf(
  WidgetTester tester,
  Widget atom,
  QuillTokens tokens,
) async {
  final boundary = GlobalKey();
  await tester.pumpWidget(
    themed(
      Center(
        child: RepaintBoundary(key: boundary, child: atom),
      ),
      tokens,
    ),
  );
  await tester.pumpAndSettle();
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  var white = 0, silver = 0, total = 0;
  await tester.runAsync(() async {
    final image = await render.toImage();
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    for (var i = 0; i < bytes.lengthInBytes; i += 4) {
      final argb = bytes.getUint32(i);
      if (argb == 0xFFFFFFFF) white++;
      if (argb == 0xC0C0C0FF) silver++;
      total++;
    }
    image.dispose();
  });
  return (white: white, silver: silver, total: total);
}
