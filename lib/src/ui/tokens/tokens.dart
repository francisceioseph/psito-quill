// Os tokens do design system `quill_ui`.
//
// Todo widget lê cor, espaço, raio, tipo e movimento daqui
// (`QuillTokens.of(context)`). Nenhum widget tem cor literal: só os arquivos
// de tema, em tokens/themes/, têm números de cor (o design_test confere).
import 'package:flutter/material.dart';

/// Strategy: o mesmo átomo desenhado de dois jeitos.
/// - modern: raio, realce suave (Claro, Escuro, Sépia, Alto contraste);
/// - bevel: bisel 3D e cinza (Clássico 97).
enum ComponentStyle { modern, bevel }

/// A mão em tudo o que clica; a seta no que está desligado (C9.3, D-106).
/// No Linux, o Material só dá a mão na web.
final clickCursor = WidgetStateMouseCursor.resolveWith(
  (states) => states.contains(WidgetState.disabled)
      ? SystemMouseCursors.basic
      : SystemMouseCursors.click,
);

/// A mesma regra para quem não resolve estados (o FocusableActionDetector e o
/// MouseRegion).
MouseCursor cursorFor({required bool enabled}) =>
    clickCursor.resolve({if (!enabled) WidgetState.disabled});

@immutable
class QuillColors {
  const QuillColors({
    required this.surface,
    required this.surfaceContainerLow,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outlineVariant,
    required this.primary,
    required this.onPrimary,
    required this.secondaryContainer,
    required this.backdrop,
    required this.paper,
    required this.paperInk,
    required this.onSecondaryContainer,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.tertiary,
    required this.tertiaryContainer,
    required this.onTertiaryContainer,
    required this.surfaceLowest,
    required this.surfaceContainer,
    required this.surfaceHigh,
    required this.surfaceHighest,
    required this.outline,
    required this.dangerContainer,
    required this.onDangerContainer,
    required this.cursor,
    required this.selection,
    required this.focusRing,
    required this.bevelLight,
    required this.bevelDark,
    this.bevelHighlight,
    this.bevelShadow,
    required this.danger,
    required this.changeInsert,
    required this.changeDelete,
    required this.changeSwap,
    required this.changeMove,
    required this.changeFormat,
    required this.labels,
  });

  // Os nomes do Material 3 estão entre parênteses (D-042). Os nomes antigos
  // ficaram para os widgets da Fase 2 continuarem certos até a Etapa 2.

  /// O fundo da janela (surface).
  final Color surface;

  /// Superfícies um tom acima: a faixa, os painéis (surfaceContainerLow).
  final Color surfaceContainerLow;

  /// Texto e ícones (onSurface, onSurfaceVariant).
  final Color onSurface, onSurfaceVariant;

  /// Divisórias e contornos de campo (outlineVariant).
  final Color outlineVariant;

  /// A cor da marca (primary, onPrimary).
  final Color primary, onPrimary;

  /// Ligado, aba atual, item escolhido (secondaryContainer e o texto sobre ele).
  final Color secondaryContainer, onSecondaryContainer;

  /// Destaque mais forte (primaryContainer): "direto" no Revelar formatação.
  final Color primaryContainer, onPrimaryContainer;

  /// As abas de contexto, Tabela e Imagem (tertiary e o container).
  final Color tertiary, tertiaryContainer, onTertiaryContainer;

  /// Os cinco tons de superfície: campos (lowest), a área do documento
  /// (container), o realce do mouse (high), trilhos e fundos (highest).
  final Color surfaceLowest, surfaceContainer, surfaceHigh, surfaceHighest;

  /// O contorno forte: botões segmentados, chaves desligadas (outline).
  final Color outline;

  /// Atrás das páginas.
  final Color backdrop;

  /// O papel e a tinta. Também viram o esquema de cor do LibreOffice.
  final Color paper, paperInk;
  final Color cursor, selection, focusRing;
  final Color bevelLight, bevelDark;

  /// O bisel do Windows 95 tem duas camadas (D-110): por fora, [bevelLight] em
  /// cima e [bevelShadow] embaixo; por dentro, [bevelHighlight] e [bevelDark].
  /// Sem elas, a camada de fora e a de dentro usam as duas de sempre.
  final Color? bevelHighlight, bevelShadow;

  /// Erro (error, errorContainer e o texto sobre ele).
  final Color danger, dangerContainer, onDangerContainer;

  /// As marcas da Revisão (M7, emenda ao D-089): o texto inserido e o
  /// apagado. No perfil do motor (`Revision/TextDisplay`), o par do esquema
  /// que o motor desenha; num tema escuro, o do claro irmão, que a inversão
  /// (D-074) clareia. Aqui, também os ícones do painel Alterações.
  final Color changeInsert, changeDelete;

  /// A troca (só no painel e no cartão: na página ela tem as duas de cima),
  /// o texto movido e o que só mudou de forma (D-158). O verde do movido é o
  /// do LibreOffice, que não se escolhe: aqui, o tom dele com contraste no
  /// painel. A formatação vai ao perfil do motor, como as duas de cima.
  final Color changeSwap, changeMove, changeFormat;

  /// Os rótulos de cor do fichário (D-071): vermelho, laranja, verde, azul e
  /// roxo, nessa ordem. São marcas pequenas ao lado do nome, nunca fundo.
  final List<Color> labels;

  QuillColors lerp(QuillColors o, double t) => QuillColors(
    surface: Color.lerp(surface, o.surface, t)!,
    surfaceContainerLow: Color.lerp(
      surfaceContainerLow,
      o.surfaceContainerLow,
      t,
    )!,
    onSurface: Color.lerp(onSurface, o.onSurface, t)!,
    onSurfaceVariant: Color.lerp(onSurfaceVariant, o.onSurfaceVariant, t)!,
    outlineVariant: Color.lerp(outlineVariant, o.outlineVariant, t)!,
    primary: Color.lerp(primary, o.primary, t)!,
    onPrimary: Color.lerp(onPrimary, o.onPrimary, t)!,
    secondaryContainer: Color.lerp(
      secondaryContainer,
      o.secondaryContainer,
      t,
    )!,
    backdrop: Color.lerp(backdrop, o.backdrop, t)!,
    paper: Color.lerp(paper, o.paper, t)!,
    paperInk: Color.lerp(paperInk, o.paperInk, t)!,
    onSecondaryContainer: Color.lerp(
      onSecondaryContainer,
      o.onSecondaryContainer,
      t,
    )!,
    primaryContainer: Color.lerp(primaryContainer, o.primaryContainer, t)!,
    onPrimaryContainer: Color.lerp(
      onPrimaryContainer,
      o.onPrimaryContainer,
      t,
    )!,
    tertiary: Color.lerp(tertiary, o.tertiary, t)!,
    tertiaryContainer: Color.lerp(tertiaryContainer, o.tertiaryContainer, t)!,
    onTertiaryContainer: Color.lerp(
      onTertiaryContainer,
      o.onTertiaryContainer,
      t,
    )!,
    surfaceLowest: Color.lerp(surfaceLowest, o.surfaceLowest, t)!,
    surfaceContainer: Color.lerp(surfaceContainer, o.surfaceContainer, t)!,
    surfaceHigh: Color.lerp(surfaceHigh, o.surfaceHigh, t)!,
    surfaceHighest: Color.lerp(surfaceHighest, o.surfaceHighest, t)!,
    outline: Color.lerp(outline, o.outline, t)!,
    dangerContainer: Color.lerp(dangerContainer, o.dangerContainer, t)!,
    onDangerContainer: Color.lerp(onDangerContainer, o.onDangerContainer, t)!,
    cursor: Color.lerp(cursor, o.cursor, t)!,
    selection: Color.lerp(selection, o.selection, t)!,
    focusRing: Color.lerp(focusRing, o.focusRing, t)!,
    bevelLight: Color.lerp(bevelLight, o.bevelLight, t)!,
    bevelDark: Color.lerp(bevelDark, o.bevelDark, t)!,
    bevelHighlight: Color.lerp(bevelHighlight, o.bevelHighlight, t),
    bevelShadow: Color.lerp(bevelShadow, o.bevelShadow, t),
    danger: Color.lerp(danger, o.danger, t)!,
    changeInsert: Color.lerp(changeInsert, o.changeInsert, t)!,
    changeDelete: Color.lerp(changeDelete, o.changeDelete, t)!,
    changeSwap: Color.lerp(changeSwap, o.changeSwap, t)!,
    changeMove: Color.lerp(changeMove, o.changeMove, t)!,
    changeFormat: Color.lerp(changeFormat, o.changeFormat, t)!,
    labels: [
      for (var i = 0; i < labels.length; i++)
        Color.lerp(labels[i], o.labels[i], t)!,
    ],
  );
}

@immutable
class QuillSpace {
  const QuillSpace({
    this.xs = 2,
    this.sm = 4,
    this.md = 8,
    this.lg = 12,
    this.xl = 20,
  });
  final double xs, sm, md, lg, xl;
}

@immutable
class QuillRadius {
  const QuillRadius({required this.control, required this.panel});
  final double control, panel;
}

/// Os papéis do texto, como Design Tokens (D-042, D-104): o widget diz o que o
/// texto é, e o tema diz o tamanho. Nenhum tamanho de letra fica fora dos
/// arquivos de tema (o `tokens_test` confere).
@immutable
class QuillFont {
  const QuillFont({
    required this.family,
    this.monoFamily,
    this.title = const TextStyle(
      fontSize: 16,
      fontWeight: FontWeight.w600,
      height: 1.25,
    ),
    this.subtitle = const TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.25,
    ),
    this.body = const TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      height: 1.35,
    ),
    this.bodySmall = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.3,
    ),
    this.caption = const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.2,
    ),
    this.tabular = const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.2,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    this.mono = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.35,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
    this.group = const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      height: 1.3,
    ),
    this.ruler = const TextStyle(fontSize: 9),
    this.badge = const TextStyle(fontSize: 10),
    this.sample = const TextStyle(fontSize: 15),
    this.glyph = const TextStyle(fontSize: 20),
    this.stylePreview = const TextStyle(fontSize: 13, height: 1.1),
  });

  final String? family;
  final String? monoFamily;

  /// Títulos de janelas, diálogos e cabeçalhos principais de painel.
  final TextStyle title;

  /// Abas da faixa/ribbon, abas de documento e subtítulos de seção.
  final TextStyle subtitle;

  /// Texto padrão da UI: menus, botões, campos de texto e listas.
  final TextStyle body;

  /// Textos secundários, descrições de opções e atalhos.
  final TextStyle bodySmall;

  /// Legendas, labels de ícones na faixa e anotações curtas.
  final TextStyle caption;

  /// Contadores, zoom, coordenadas e status bar (números não saltam).
  final TextStyle tabular;

  /// Trechos técnicos, fórmulas, IDs ou inspeção estrutural.
  final TextStyle mono;

  /// O nome de um grupo de controles ("Cor da fonte", "Recuos"): o tamanho do
  /// [bodySmall], mais forte, para se ver onde o grupo começa.
  final TextStyle group;

  /// Os números da régua.
  final TextStyle ruler;

  /// As etiquetas pequenas: a da marca arrastada na régua, o "direto" / "do
  /// estilo", o atalho e o nome no cartão de estilo da faixa.
  final TextStyle badge;

  /// O nome de uma fonte desenhado nela mesma.
  final TextStyle sample;

  /// O caractere na grade dos caracteres especiais.
  final TextStyle glyph;

  /// A base da amostra no cartão de estilo; o tamanho relativo do estilo no
  /// documento a multiplica.
  final TextStyle stylePreview;
}

@immutable
class QuillMotion {
  const QuillMotion({
    this.fast = const Duration(milliseconds: 90),
    this.normal = const Duration(milliseconds: 180),
  });

  final Duration fast, normal;

  /// Reduzir movimento (D-067): as transições acontecem na hora.
  static const none = QuillMotion(fast: Duration.zero, normal: Duration.zero);

  /// O piscar do cursor (desenhado pelo Flutter, sem tocar no motor).
  Duration get caretBlink => const Duration(milliseconds: 530);
}

@immutable
class QuillDensity {
  const QuillDensity({
    this.control = 36,
    this.toolbar = 48,
    this.statusBar = 32,
    this.icon = 22,
  });

  /// O padrão: botões de 36 px. O desenho pedia 32, como o Google Docs, mas
  /// a faixa tem muitos mais comandos e ficou difícil de acertar (D-049).
  static const compact = QuillDensity();

  /// Mais fácil de acertar (Acessibilidade › Botões maiores).
  static const comfortable = QuillDensity(
    control: 44,
    toolbar: 56,
    statusBar: 32,
    icon: 24,
  );

  /// A altura de um botão, a da barra de ferramentas e a da barra de status.
  final double control, toolbar, statusBar;

  /// O tamanho dos ícones nos botões.
  final double icon;
}

class QuillTokens extends ThemeExtension<QuillTokens> {
  const QuillTokens({
    required this.id,
    required this.brightness,
    required this.colors,
    required this.radius,
    required this.font,
    required this.component,
    required this.paperScheme,
    this.space = const QuillSpace(),
    this.motion = const QuillMotion(),
    this.density = const QuillDensity(),
  });

  /// "claro", "escuro"...
  final String id;
  final Brightness brightness;
  final QuillColors colors;
  final QuillSpace space;
  final QuillRadius radius;
  final QuillFont font;
  final QuillMotion motion;
  final QuillDensity density;
  final ComponentStyle component;

  /// Nome do esquema de cor do LibreOffice para este tema.
  final String paperScheme;

  static QuillTokens of(BuildContext context) =>
      Theme.of(context).extension<QuillTokens>()!;

  @override
  QuillTokens copyWith({
    QuillColors? colors,
    ComponentStyle? component,
    QuillDensity? density,
    QuillMotion? motion,
  }) => QuillTokens(
    id: id,
    brightness: brightness,
    colors: colors ?? this.colors,
    radius: radius,
    font: font,
    component: component ?? this.component,
    paperScheme: paperScheme,
    space: space,
    motion: motion ?? this.motion,
    density: density ?? this.density,
  );

  @override
  QuillTokens lerp(QuillTokens? other, double t) {
    if (other == null) return this;
    return (t < 0.5 ? this : other).copyWith(
      colors: colors.lerp(other.colors, t),
    );
  }

  /// O ThemeData do Flutter montado a partir dos tokens, para o que vem do
  /// framework (seleção de texto, barras de rolagem) seguir o tema.
  ThemeData toThemeData() {
    // O ColorScheme do M3 com os papéis dos tokens, sem `fromSeed`: os tons
    // já vêm prontos nos arquivos de tema (iguais aos do desenho).
    final scheme = ColorScheme(
      brightness: brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryContainer,
      onPrimaryContainer: colors.onPrimaryContainer,
      secondary: colors.onSecondaryContainer,
      onSecondary: colors.surfaceLowest,
      secondaryContainer: colors.secondaryContainer,
      onSecondaryContainer: colors.onSecondaryContainer,
      tertiary: colors.tertiary,
      onTertiary: colors.surfaceLowest,
      tertiaryContainer: colors.tertiaryContainer,
      onTertiaryContainer: colors.onTertiaryContainer,
      error: colors.danger,
      onError: colors.surfaceLowest,
      errorContainer: colors.dangerContainer,
      onErrorContainer: colors.onDangerContainer,
      surface: colors.surface,
      onSurface: colors.onSurface,
      onSurfaceVariant: colors.onSurfaceVariant,
      surfaceContainerLowest: colors.surfaceLowest,
      surfaceContainerLow: colors.surfaceContainerLow,
      surfaceContainer: colors.surfaceContainer,
      surfaceContainerHigh: colors.surfaceHigh,
      surfaceContainerHighest: colors.surfaceHighest,
      outline: colors.outline,
      outlineVariant: colors.outlineVariant,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      visualDensity: VisualDensity.compact,
      colorScheme: scheme,
      scaffoldBackgroundColor: colors.surface,
      fontFamily: font.family,
      textTheme: _textTheme(),
      tooltipTheme: _tooltipTheme(),
      // A mão (C9.3): um tema por tipo de controle do Material que clica.
      textButtonTheme: TextButtonThemeData(style: _handButton),
      filledButtonTheme: FilledButtonThemeData(style: _handButton),
      iconButtonTheme: IconButtonThemeData(style: _handButton),
      checkboxTheme: CheckboxThemeData(mouseCursor: clickCursor),
      radioTheme: RadioThemeData(mouseCursor: clickCursor),
      switchTheme: SwitchThemeData(mouseCursor: clickCursor),
      listTileTheme: ListTileThemeData(mouseCursor: clickCursor),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(
          colors.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      ),
      // Os menus (de contexto, do tema 97) e os diálogos seguem o tema.
      popupMenuTheme: PopupMenuThemeData(
        mouseCursor: clickCursor,
        color: colors.surfaceContainer,
        surfaceTintColor: colors.surfaceContainer,
        textStyle: font.body.copyWith(
          color: colors.onSurface,
          fontFamily: font.family,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.control),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius.panel),
          side: component == ComponentStyle.bevel
              ? BorderSide(color: colors.bevelDark, width: 2)
              : BorderSide.none,
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surfaceContainer),
          surfaceTintColor: WidgetStatePropertyAll(colors.surfaceContainer),
          side: WidgetStatePropertyAll(
            BorderSide(color: colors.outlineVariant),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(radius.control),
            ),
          ),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: space.sm),
          ),
        ),
      ),
      menuBarTheme: MenuBarThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(colors.surface),
          surfaceTintColor: WidgetStatePropertyAll(colors.surface),
          elevation: const WidgetStatePropertyAll(0),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
        ),
      ),
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          mouseCursor: clickCursor,
          backgroundColor: _menuHighlight(
            colors.primaryContainer,
            ground: true,
          ),
          iconColor: _menuHighlight(colors.onPrimaryContainer),
          // Itens de menu com a altura de um controle, como os do Office (D-049).
          minimumSize: WidgetStatePropertyAll(
            Size(
              0,
              density.control + (component == ComponentStyle.bevel ? 6 : 0),
            ),
          ),
          padding: WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: space.lg),
          ),
          iconSize: WidgetStatePropertyAll(density.icon - 2),
          foregroundColor: _menuHighlight(
            colors.onPrimaryContainer,
            rest: colors.onSurface,
          ),
          overlayColor: WidgetStatePropertyAll(
            component == ComponentStyle.bevel
                ? colors.surfaceHigh.withValues(alpha: 0)
                : colors.surfaceHigh,
          ),
          textStyle: WidgetStatePropertyAll(
            font.body.copyWith(fontFamily: font.family),
          ),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: colors.onSurface,
        selectionColor: colors.selection,
      ),
      extensions: [this],
    );
  }

  static final _handButton = ButtonStyle(mouseCursor: clickCursor);

  /// A abertura dos menus que o Flutter anima (`showMenu`): no 97, o desdobrar
  /// curto e linear do Windows 98; com "reduzir movimento", na hora.
  AnimationStyle? get popupAnimation {
    if (component != ComponentStyle.bevel) return null;
    if (motion.fast == Duration.zero) return AnimationStyle.noAnimation;
    return const AnimationStyle(
      duration: Duration(milliseconds: 140),
      curve: Curves.linear,
    );
  }

  /// A cor de um item de menu: no bisel, o item sob o mouse ou com o foco usa
  /// [highlight], o bloco cheio do 97; fora disso, e no moderno, [rest]
  /// (null: o padrão do Material).
  /// Com [ground], é o fundo: o item desligado fica no cinza do menu (a cor
  /// do texto desligado nunca é fundo).
  WidgetStateProperty<Color?>? _menuHighlight(
    Color highlight, {
    Color? rest,
    bool ground = false,
  }) {
    // Item desligado: mais claro, em qualquer tema.
    final off = ground ? null : colors.onSurface.withValues(alpha: 0.38);
    if (component != ComponentStyle.bevel) {
      return WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled) ? off : rest,
      );
    }
    return WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? off
          : states.any(
              const {
                WidgetState.hovered,
                WidgetState.focused,
                WidgetState.pressed,
              }.contains,
            )
          ? highlight
          : rest,
    );
  }

  /// Os papéis de texto do Material ditos pelos nossos (C9.2): o que o
  /// framework desenha sozinho sai no tamanho e na fonte do tema.
  TextTheme _textTheme() {
    TextStyle role(TextStyle style, [FontWeight? weight]) =>
        style.copyWith(fontFamily: font.family, fontWeight: weight);
    final title = role(font.title);
    final body = role(font.body);
    return TextTheme(
      displayLarge: title,
      displayMedium: title,
      displaySmall: title,
      headlineLarge: title,
      headlineMedium: title,
      headlineSmall: title,
      titleLarge: title,
      titleMedium: role(font.subtitle),
      titleSmall: role(font.body, FontWeight.w600),
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: role(font.bodySmall),
      labelLarge: role(font.body, FontWeight.w500),
      labelMedium: role(font.bodySmall, FontWeight.w500),
      labelSmall: role(font.caption),
    );
  }

  /// A dica: no bisel, o amarelo com contorno do 97; no moderno, as cores do
  /// texto e do fundo trocadas.
  TooltipThemeData _tooltipTheme() {
    final bevel = component == ComponentStyle.bevel;
    final background = bevel ? colors.tertiaryContainer : colors.onSurface;
    final ink = bevel ? colors.onTertiaryContainer : colors.surface;
    return TooltipThemeData(
      textStyle: font.bodySmall.copyWith(color: ink, fontFamily: font.family),
      decoration: BoxDecoration(
        color: background,
        border: bevel ? Border.all(color: colors.onTertiaryContainer) : null,
        borderRadius: BorderRadius.circular(radius.control),
      ),
    );
  }
}
