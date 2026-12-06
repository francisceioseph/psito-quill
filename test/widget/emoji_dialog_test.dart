import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psito_quill/src/settings/settings.dart';
import 'package:psito_quill/src/ui/organisms/emoji_data.dart';
import 'package:psito_quill/src/ui/organisms/emoji_dialog.dart';
import 'package:psito_quill/src/ui/tokens/themes/themes.dart';

import 'helpers.dart';

void main() {
  final tsv = File('assets/emoji/emoji.tsv').readAsStringSync();

  test(
    'o arquivo tem todos os grupos e emojis, com nome e variante de pele',
    () {
      final groups = parseEmoji(tsv);
      expect(groups.length, 9);
      final all = [for (final g in groups) ...g.items];
      expect(all.length, greaterThan(1800));
      expect(all.every((e) => e.char.isNotEmpty && e.pt.isNotEmpty), isTrue);
      final wave = all.firstWhere((e) => e.char == '👋');
      expect(wave.pt, 'mão acenando');
      expect(wave.withTone(0), '👋');
      expect(wave.withTone(3), '👋🏽');
      expect(wave.withTone(5), '👋🏿');
      // Sem variante de pele, o tom não muda nada.
      expect(all.firstWhere((e) => e.char == '🌵').withTone(4), '🌵');
    },
  );

  testWidgets('a busca acha pelo nome e escolher devolve o emoji no tom', (
    tester,
  ) async {
    final settings = Settings(null)..emojiTone = 2;
    String? picked;
    await tester.pumpWidget(
      themed(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                picked = await showEmojiPicker(context, settings),
            child: const Text('abrir'),
          ),
        ),
        claro,
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'mão acenando');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Inserir mão acenando'));
    await tester.pumpAndSettle();
    expect(picked, '👋🏼');
    expect(settings.emojiRecents, ['👋🏼']);
  });
}
