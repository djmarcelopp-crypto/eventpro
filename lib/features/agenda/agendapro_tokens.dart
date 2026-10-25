import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Feature-scoped AgendaPRO design tokens (PLAY 021).
///
/// This layer lives **inside** the Agenda feature. It references the official
/// `AppColors` (single source of truth) and only *adds* values that the global
/// theme does not provide, such as the interaction/focus cyan `#00E5FF`. It
/// never modifies `AppColors` / `AppTheme` / `core`.
///
/// Identity (Design Freeze PLAY 021 / reference image):
/// - Background `#121212`, surfaces `#1E1E1E`, borders `#2A2A2A`.
/// - Gold `#D4AF37` is **extremely scarce**: primary action + Power Mode
///   OPERATION LED + CONFLITO tag only.
/// - Cyan `#00E5FF` is reserved **only** for interaction / focus / selection.
abstract final class AgendaProTokens {
  // -------------------------------------------------------------------------
  // Identity surfaces
  // -------------------------------------------------------------------------
  /// AGENDA INTELIGENTE EM PRETO E DOURADO — a tela aprovada é PRETA de
  /// verdade (#050505/#080808) e os módulos são apenas um degrau acima
  /// (#0A0A0A). Os cinzas de console do PLAY 021 (#121212/#1E1E1E) são claros
  /// demais para esta composição: aqui o contraste vem do desenho (hairline
  /// #1F1F1F + dourado), nunca de massas cinzentas.
  static const Color background = Color(0xFF050505);
  static const Color surface = Color(0xFF0A0A0A);
  static const Color surfaceVariant = Color(0xFF141414);
  static const Color border = Color(0xFF1F1F1F);

  /// CHASSIS (PLAY 023/024 — Camada 1/2). O #121212 não é background: é o
  /// CORPO usinado do console. Praticamente plano, com um gradiente radial
  /// EXTREMAMENTE discreto (luz de ambiente subindo do centro do rack, sem
  /// nunca virar decoração) e um véu de robustez nas bordas (a massa do
  /// metal). Nenhuma textura perceptível; profundidade vem dos módulos.
  /// O CORPO FÍSICO do console (PLAY 031). Não é um background/vazio: é a
  /// massa metálica do equipamento. Essencialmente plana e escura; o único
  /// modelado é uma vinheta quase imperceptível nas bordas (o sistema do
  /// chassi rebaixa rumo às arestas), SEM luz de tela/glassmorphism. Toda a
  /// profundidade visível vem dos módulos (hardwareDepth/metalBezel), nunca
  /// do fundo.
  static const BoxDecoration chassisBody = BoxDecoration(
    color: Color(0xFF050505),
    gradient: RadialGradient(
      center: Alignment(0, 0.1),
      radius: 1.4,
      colors: [Color(0xFF0A0A0A), Color(0xFF060606), Color(0xFF040404)],
      stops: [0.0, 0.55, 1.0],
    ),
  );

  // -------------------------------------------------------------------------
  // Action hierarchy: gold is scarce, cyan is interaction-only
  // -------------------------------------------------------------------------
  /// Ouro da referência, AMOSTRADO no mockup aprovado: o CTA mede #E3B019 e a
  /// pílula da aba ativa #DEAE1D (o #FCB613 anterior era mais alaranjado que o
  /// material dourado da referência).
  static const Color primaryAction = Color(0xFFE3B019);
  static const Color onPrimaryAction = AppColors.background; // #121212

  /// Interaction / focus / selection — cyan. Used by the selected calendar
  /// ring, focus outlines and hover affordances. Never for brand or bulk.
  static const Color interaction = Color(0xFF00E5FF);

  // -------------------------------------------------------------------------
  // Text
  // -------------------------------------------------------------------------
  static const Color textPrimary = AppColors.white; // #FFFFFF
  static const Color textSecondary = AppColors.secondaryText; // #BEBEBE
  /// Off-white suave para a assinatura da data — serif contemporânea de
  /// CONTRASTE REDUZIDO (protagonista quieta, não masthead).
  static const Color signatureSoftWhite = Color(0xFFD4D4D4);
  static const Color textMuted = Color(0xFF8E8E8E);
  static const Color textOnGold = AppColors.background; // #121212

  // -------------------------------------------------------------------------
  // Status — semantic only (officially sourced)
  // -------------------------------------------------------------------------
  static const Color statusConfirmed = AppColors.success; // #2E8B57
  static const Color statusProposal = AppColors.warning; // #FFC107
  static const Color statusBlock = Color(0xFF9E9E9E);
  static const Color statusConflict = AppColors.primary; // gold #D4AF37
  static const Color statusError = AppColors.error; // #CF6679

  // -------------------------------------------------------------------------
  // Radius
  // -------------------------------------------------------------------------
  static const double radiusCard = 12.0;
  static const double radiusCell = 10.0;
  static const double radiusPill = 999.0;

  // -------------------------------------------------------------------------
  // Spacing (4/8px base scale)
  // -------------------------------------------------------------------------
  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 16.0;
  static const double spaceLg = 24.0;
  static const double spaceXl = 32.0;
  static const double space2xl = 48.0;

  // -------------------------------------------------------------------------
  // Borders & strokes
  // -------------------------------------------------------------------------
  static const double borderThin = 1.0;
  static const double borderFocus = 2.0;

  /// Thickness of the semantic vertical bar on event cards (4px, freeze final).
  static const double statusBarHeight = 4.0;

  // -------------------------------------------------------------------------
  // MASTER REFERENCE FINAL v1.0 (EVP-PLAY-AGENDAPRO-001) — tokens visuais
  // da Central de Operações. Fidelidade pixel-perfect à referência congelada.
  // -------------------------------------------------------------------------

  // --- Date (serif técnica contemporânea) ---
  /// Tamanho da DATA como assinatura da marca (serif técnica). 34px, light.
  static const double dataSerifSize = 34.0;

  /// MASTER REFERENCE — DATA HERO do cabeçalho wide.
  ///
  /// Medida na referência (Mockup da Agenda OPPER PRO.png, 1586×992): a tinta da data vai
  /// de y104 a y149 (~45px de altura de tinta) e ocupa ~672px de largura para
  /// "Domingo, 15 de novembro de 2026". É o MAIOR elemento tipográfico da tela
  /// e é o que estabelece a escala premium da composição — sem ele o cabeçalho
  /// fica baixo e o painel AGENDA DO DIA sobe, deixando um vazio no rodapé da
  /// coluna esquerda. Caixa mista, COM o ano, e tinta branca (não off-white):
  /// na referência a data é protagonista, não assinatura discreta.
  static const double dataSerifHeroSize = 44.0;

  static const TextStyle typoDataSerifHero = TextStyle(
    fontFamily: 'Playfair Display',
    fontSize: dataSerifHeroSize,
    fontWeight: FontWeight.w400,
    color: textPrimary,
    height: 1.05,
    letterSpacing: 0.2,
  );

  /// Data em SERIF TÉCNICA CONTEMPORÂNEA (única fonte que usa serif além da
  /// própria data): peso LIGHT 300, tracking 0.02em, OFFWHITE #D4D4D4 com
  /// CONTRASTE REDUZIDO (protagonista quieta, nunca masthead).
  static const TextStyle typoDataSerif = TextStyle(
    fontFamily: 'Playfair Display',
    fontSize: dataSerifSize,
    fontWeight: FontWeight.w300,
    color: signatureSoftWhite, // #D4D4D4 off-white
    height: 1.1,
    letterSpacing: 0.02 * 40, // 0.02em sobre o corpo da data (px)
  );

  // --- Sidebar (nav rail da Central de Operações) ---
  /// Largura fixa da sidebar: 200px.
  static const double sidebarWidth = 200.0;

  /// Fundo da sidebar: #121212 (mesma cor do corpo, silêncio radical).
  static const Color sidebarBackground = Color(0xFF121212);

  /// Indicador dourado de item ativo: 3px.
  static const double sidebarIndicatorWidth = 3.0;
  static const double sidebarItemHeight = 40.0;

  // --- Event card anatomy (a–f) ---
  /// LED circular semântico: diâmetro do piloto do card.
  static const double ledCardSize = 8.0;

  /// GLOW do LED do card: blur 6px, opacity 0.5 (bloom contido e quieto).
  static List<BoxShadow> ledCardGlow(Color led) {
    return [
      BoxShadow(
        color: led.withValues(alpha: 0.5),
        blurRadius: 6,
        spreadRadius: 1,
        offset: Offset.zero,
      ),
    ];
  }

  /// Divisor vertical semântico fino do card: 3px.
  static const double cardDividerWidth = 3.0;

  // --- IA PRESENCE orbe ---
  /// Orbe dourado proprietário da Intelligence: 32px (núcleo + halo).
  static const double orbSize = 32.0;
  static const double orbHaloSize = 48.0;

  /// GLOW SUTIL do orbe (reduzido — HANDOFF v1.0): a IA é o elemento MAIS
  /// silencioso da tela; o dourado apenas sinaliza presença, sem brilho forte.
  static List<BoxShadow> orbGlow() {
    return [
      BoxShadow(
        color: const Color(0xFFD4AF37).withValues(alpha: 0.30),
        blurRadius: 8,
        spreadRadius: 1,
        offset: Offset.zero,
      ),
      BoxShadow(
        color: const Color(0xFFD4AF37).withValues(alpha: 0.12),
        blurRadius: 16,
        spreadRadius: 2,
        offset: Offset.zero,
      ),
    ];
  }

  // -------------------------------------------------------------------------
  // MASTER REFERENCE v1.0 — cores oficiais dos estados dos cards
  // (HANDOFF VISUAL). LED + divisor usam estas cores EXATAS.
  // -------------------------------------------------------------------------
  /// Verde oficial do estado Confirmado (#34C759).
  static const Color statusCardConfirmed = Color(0xFF34C759);

  /// Âmbar oficial do estado Proposta / conflito (#D4AF37).
  static const Color statusCardProposal = Color(0xFFD4AF37);

  /// Cinza oficial do estado Bloqueio (#8E8E8E).
  static const Color statusCardBlock = Color(0xFF8E8E8E);

  /// Azul oficial do estado Evento (#0A84FF).
  ///
  /// Evento real independente de orçamento: não é Confirmado (verde, que
  /// significa orçamento aprovado) nem Proposta (âmbar) nem Bloqueio (cinza,
  /// que significa "período indisponível", não trabalho a executar).
  static const Color statusCardEvent = Color(0xFF0A84FF);

  // -------------------------------------------------------------------------
  // HARDWARE LANGUAGE (PLAY 021 — identidade)
  //
  // Move a AgendaPRO da "sensação de app" para a sensação de um
  // EQUIPAMENTO PROFISSIONAL DE EVENTOS (console / mixer / controladora /
  // rack). A composição (posição 31) NÃO muda — apenas o acabamento dos
  // componentes: filetes precisos de chassi (não cantos de widget), painéis
  // com relevo, sombras de profundidade empilhada (não drop shadow de app),
  // LEDs como pilot lights com emissão direcional, chaves com acabamento de
  // tecla de hardware e hover tátil com brilho de borda.
  // -------------------------------------------------------------------------

  // --- Chassis / panel ---
  /// Fillet industrial (quase quadrado, ângulo maquinado) para chassi e
  /// módulos. Todos os módulos da marca usam o MESMO raio 12px (PLAY 023 —
  /// Camada 1: mesma empresa, mesma borda, mesma sombra, mesma linguagem).
  static const double radiusChassis = 12.0;

  /// Filete fino para células de console / teclas (ângulo menor).
  static const double radiusMachine = 4.0;

  /// Hairline de topo (reflexo de chassi) — linha clara simula o bisel
  /// superior iluminado de um painel de hardware sob luz ambiente.
  static const Color chassisTopEdge = Color(0xFF3A3A3A);

  /// Recesso de chassi (linha inferior mais escura que aprofunda o painel).
  static const Color chassisBottomEdge = Color(0xFF171717);

  /// Lista de sombras de "equipamento empilhado": camada base apertada e
  /// dura mais uma camada de contato — profundidade de rack, não de app.
  static List<BoxShadow> hardwareDepth({int stacks = 1}) {
    final depth = stacks.toDouble();
    return [
      // Contato duro com a superfície inferior.
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.55),
        blurRadius: 1,
        offset: Offset(0, 1 + depth),
      ),
      // Camada de empilhamento sutil.
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.28),
        blurRadius: 5 + depth * 2,
        offset: Offset(0, 2 + depth * 2),
      ),
    ];
  }

  /// Hover tátil de hardware: brilho de borda sutil (emissão de borda), não
  /// elevação inflada de app. Combinar com um leve `hardwareDepth(stacks:1)`.
  static List<BoxShadow> hardwareHoverGlow() {
    return [
      BoxShadow(
        color: const Color(0xFF2A2A2A).withValues(alpha: 0.40),
        blurRadius: 6,
        spreadRadius: 0.5,
        offset: Offset.zero,
      ),
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.40),
        blurRadius: 2,
        offset: const Offset(0, 1),
      ),
    ];
  }

  // --- LED / pilot light (emissão direcional) ---
  /// Glow de piloto: núcleo brilhante + halo de emissão, simulando LED de
  /// equipamento (brilho com ângulo, não splash decorativo).
  static List<BoxShadow> ledEmission(Color led) {
    return [
      BoxShadow(
        color: led.withValues(alpha: 0.85),
        blurRadius: 2,
        spreadRadius: 1,
        offset: Offset.zero,
      ),
      BoxShadow(
        color: led.withValues(alpha: 0.35),
        blurRadius: 6,
        spreadRadius: 1,
        offset: Offset.zero,
      ),
    ];
  }

  // --- LED GLOW SUTIL (PREMIUM FINISH) ---
  /// Emissão SUTIL para os pilot lights dos cards: halo contido e quieto,
  /// menos brilho que o LED de hardware — o estado sinaliza sem gritar.
  static List<BoxShadow> ledEmissionSubtle(Color led) {
    return [
      BoxShadow(
        color: led.withValues(alpha: 0.55),
        blurRadius: 2,
        spreadRadius: 0.5,
        offset: Offset.zero,
      ),
      BoxShadow(
        color: led.withValues(alpha: 0.18),
        blurRadius: 5,
        spreadRadius: 0.5,
        offset: Offset.zero,
      ),
    ];
  }

  // --- CARD FACE (PREMIUM FINISH) ---
  /// Sombra base do card-módulo: praticamente plana, apenas uma linha de
  /// contato com a superfície (profundidade de módulo usinado, sem blur de
  /// app). A peça é definida pela borda hairline e pela superfície limpa.
  static List<BoxShadow> cardFaceShadow() {
    return [
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.35),
        blurRadius: 1,
        offset: const Offset(0, 1),
      ),
    ];
  }

  /// Hover do card: elevação MÍNIMA — leve deslocamento + brilho de borda
  /// sutil (chassisTopEdge). Nunca drop-shadow inflado.
  static List<BoxShadow> cardFaceHoverShadow() {
    return [
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.45),
        blurRadius: 3,
        offset: const Offset(0, 2),
      ),
      BoxShadow(
        color: const Color(0xFF3A3A3A).withValues(alpha: 0.35),
        blurRadius: 0,
        spreadRadius: 0,
        offset: const Offset(0, -1),
      ),
    ];
  }

  // --- Mechanical key (chave de hardware) ---
  /// Corpo de tecla: relevo superior claro + cavidade, acabamento de tecla
  /// emoldurada de console (Pioneer/Allen&Heath feel).
  static List<BoxShadow> keyPressDepth({required bool pressed}) {
    return [
      BoxShadow(
        color: pressed ? Colors.transparent : const Color(0xFF3A3A3A),
        blurRadius: 0,
        offset: const Offset(0, 1),
      ),
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: pressed ? 0.5 : 0.35),
        blurRadius: pressed ? 1 : 3,
        offset: Offset(0, pressed ? 1 : 2),
      ),
    ];
  }

  /// Borda interna de chassi (cavidade) para painéis e módulos.
  static BoxDecoration machineChassis({
    Color fill = surface,
    double radius = radiusChassis,
    Color? edge = border,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: shadows ?? hardwareDepth(),
      border: Border.all(color: edge ?? border),
    );
  }

  // =========================================================================
  // MATERIAL FINISH (PLAY 021-B — direção de arte: EQUIPAMENTO PREMIUM).
  //
  // Realismo de materiais SEM adicionar cores nem efeitos gratuitos. Usa
  // apenas tons do próprio graphite para sugerir VIDRO, METAL escovado,
  // bisel e iluminação de ambiente (phantom light de rack).
  //
  // - biscel externo (metal): borda dupla clara+escura em relevo.
  // - insert de vidro: painel com leve translucidez, reflexo superior
  //   (sheen em linha diagonal) e vinheta mínima.
  // - metal escovado: gradiente linear quase imperceptível.
  // =========================================================================

  /// Superfície de módulo: MESMO material base #1E1E1E em toda a linha, com
  /// apenas um sopro de luz ambiente no topo (phantom light) que comunica a
  /// direção da iluminação — NÃO é textura escovada nem banding perceptível.
  /// PLAY 023: sem textura perceptível; o material é idêntico entre módulos.
  static const LinearGradient brushedMetalSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF202020), Color(0xFF1E1E1E), Color(0xFF1C1C1C)],
    stops: [0.0, 0.5, 1.0],
  );

  /// Luz ambiente de rack no topo (phantom light suave) sobre o fundo.
  static LinearGradient ambientTopLight(Color over) {
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [const Color(0xFF262626), over],
      stops: const [0.0, 0.55],
    );
  }

  /// Reflexo de vidro: linha diagonal de luz no topo (sheen de display).
  /// Luz de aresta maquinada (fio superior): highlight H-DURA e precisa de 1px
  /// no topo do módulo — simula o bisel fresado iluminado, NÃO um vidro
  /// fosco/glassmorphism de app. Usado como acento de usinagem sobre o metal
  /// escovado, não como efeito de interface.
  static List<BoxShadow> glassTopSheen() {
    return [
      BoxShadow(
        color: const Color(0xFF4A4A4A).withValues(alpha: 0.28),
        blurRadius: 0,
        spreadRadius: 0,
        offset: const Offset(0, -1),
      ),
    ];
  }

  /// Insert de vidro: preenche o interior de um painel com superfície de
  /// vidro escurecido (display de equips). [fill] é o corpo do vidro.
  static BoxDecoration glassInsert({
    Color fill = const Color(0xFF191919),
    double radius = radiusMachine,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: glassTopSheen(),
    );
  }

  /// Recesso usinado de display (PLAY 025): superfície recuada, "escavada" na
  /// peça de alumínio — borda escura interna (canal de recesso) sobre corpo
  /// levemente mais escuro, SEM moldura clara. Transmite que o módulo foi
  /// fresado e instalado no console, não emoldurado como uma caixa.
  static BoxDecoration displayRecess({
    Color fill = const Color(0xFF161617),
    double radius = radiusMachine,
  }) {
    return BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(radius),
      boxShadow: [
        // Canal interno de recesso — profundidade escavada.
        const BoxShadow(
          color: Color(0x66000000),
          blurRadius: 5,
          spreadRadius: 1,
          offset: Offset(0, 2),
        ),
        BoxShadow(
          color: const Color(0xFF101012).withValues(alpha: 0.8),
          blurRadius: 0,
          spreadRadius: 1,
          offset: Offset.zero,
        ),
      ],
    );
  }

  /// Bisel de metal (relevo usinado): borda dupla — linha clara externa
  /// (aresta fresada iluminada) + linha escura interna (canal de usinagem) —
  /// transmitindo construção física, robustez e precisão de fábrica.
  static List<BoxShadow> metalBezel() {
    return [
      // Aresta fresada superior — luz de máquina, precisa.
      BoxShadow(
        color: const Color(0xFF3F3F3F),
        blurRadius: 0,
        spreadRadius: 0,
        offset: const Offset(0, -1),
      ),
      // Canal de usinagem escuro logo abaixo da aresta (recesso físico).
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.55),
        blurRadius: 0,
        spreadRadius: 0,
        offset: const Offset(0, 0),
      ),
      // Sombra de contato com a superfície inferior (massa do equipamento).
      BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: 0.45),
        blurRadius: 2,
        spreadRadius: 0,
        offset: const Offset(0, 2),
      ),
    ];
  }

  /// SELO DE PAINEL (MASTER REFERENCE): na referência CADA painel da composição
  /// abre com um pequeno selo dourado de 27×27 — moldura de filete dourado com
  /// o glifo do painel — imediatamente ANTES do título. É decoração de chassi
  /// (não é um controle): nenhum toque é capturado.
  static Widget panelGlyph(IconData icon) {
    return IgnorePointer(
      child: Container(
        width: 27,
        height: 27,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: primaryAction.withValues(alpha: 0.72),
            width: 1.4,
          ),
        ),
        child: Icon(icon, size: 13, color: primaryAction),
      ),
    );
  }

  /// Parafuso de fixação machinado (PLAY 029): cabeça de fixador discreta
  /// com fenda Phillips, transmitindo que o módulo está INSTALADO/aparafusado
  /// no chassi. [size] é a cabeça (px); [active] acende o emissor só onde for
  /// sinal de estado — parafuso em si é sempre neutro.
  static Widget machinedScrew({double size = 7, bool decorative = true}) {
    const slot = Color(0xFF0A0A0C);
    return IgnorePointer(
      child: SizedBox(
        width: size,
        height: size,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final s = constraints.biggest.shortestSide;
            return Stack(
              alignment: Alignment.center,
              children: [
                // Corpo da cabeça (fundo metálico discreto).
                Container(
                  width: s,
                  height: s,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF303032), Color(0xFF1A1A1C)],
                    ),
                    border: Border.all(color: const Color(0xFF262628)),
                  ),
                ),
                // Fenda Phillips (cruzeta) — ranhura central.
                Container(width: s * 0.62, height: 1.2, color: slot),
                Transform.rotate(
                  angle: 1.5708,
                  child: Container(width: s * 0.62, height: 1.2, color: slot),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // --- Hover / focus glow for cards and interactive cells ---
  // (Hover tátil é definido por `hardwareHoverGlow` + `hardwareDepth(stacks)`,
  // que comunicam elevação de módulo — nunca um drop-shadow difuso de app.)

  // -------------------------------------------------------------------------
  // Motion — restrained (no exaggerated effects)
  // -------------------------------------------------------------------------
  static const Duration microInteractionDuration = Duration(milliseconds: 180);
  static const Curve microInteractionCurve = Curves.easeOutCubic;

  // -------------------------------------------------------------------------
  // Typography — display date protagonista (Inter-based display treatment)
  // -------------------------------------------------------------------------
  static const double displayDateSize = 64.0;
  static const double wordmarkSize = 11.0;
  static const double hourTabularSize = 14.0;
  static const double cardTitleSize = 26.0;
  static const double cardLocaleSize = 19.0;
  // PLAY AJUSTE FINAL §3 — anotação complementar do card: menor que o local,
  // cinza (textMuted), não compete com o título. Fonte discreta.
  static const double cardNoteSize = 12.0;

  static const TextStyle typoDisplayDate = TextStyle(
    fontFamily: 'Playfair Display',
    fontSize: 52,
    fontWeight: FontWeight.w500,
    color: textPrimary,
    height: 1.0,
    letterSpacing: 0.3,
  );

  /// Assinatura da marca na tela (P1 PLAY 024; lapidação PLAY 025): a DATA é
  /// o logotipo da tela — capa de revista de luxo, não título de dashboard.
  /// OFFSWHITE (contraste reduzido): serif CONTEMPORÂNEA/TÉCNICA, peso leve,
  /// tracking aberto, protagonista QUIETA — não masthead editorial clássico.
  static const TextStyle typoProductSignature = TextStyle(
    fontFamily: 'Playfair Display',
    fontSize: 40,
    fontWeight: FontWeight.w400,
    color: signatureSoftWhite,
    height: 1.0,
    letterSpacing: 1.6,
  );

  static const TextStyle typoOverline = TextStyle(
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    color: textSecondary,
    letterSpacing: 3.2,
  );

  // ---------------------------------------------------------------------------
  // MASTER REFERENCE — TIPOGRAFIA MEDIDA (Mockup da Agenda OPPER PRO.png, 1586×992)
  //
  // As tintas medidas na referência definem a ESCALA da composição. Sem elas a
  // tela fica com corpo de 11-14px em tudo e perde a sensação premium: é a
  // diferença entre três widgets empilhados e a tela da MASTER.
  // ---------------------------------------------------------------------------

  /// Contagem de compromissos do dia, ACIMA do painel do dia (MASTER: tinta de
  /// y158 a y179 — corpo de ~20px, tinta branca).
  static const TextStyle typoDayCount = TextStyle(
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w400,
    color: textPrimary,
  );

  /// Título do painel do dia (MASTER: "AGENDA DO DIA" mede 12px de altura de
  /// caixa em x121→x268 — corpo de ~16px, dourado, tracking aberto).
  static const TextStyle typoPanelTitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: primaryAction,
    letterSpacing: 2.4,
  );

  /// Contagem DENTRO do painel, na MESMA linha do título (MASTER: "2 eventos"
  /// em x878, alinhado à direita, y241 — a mesma linha de "AGENDA DO DIA").
  static const TextStyle typoPanelCounter = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: textPrimary,
    letterSpacing: 0.3,
  );

  /// TIMBRE DA FOLHA DO DIA — a data do dia aberto ("26 SET 2026") no cabeçalho
  /// do painel AGENDA DO DIA. Overline discreta: dá leitura imediata de QUAL
  /// dia está na folha sem competir com o título dourado nem com a contagem.
  static const TextStyle typoSheetDate = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    color: textMuted,
    letterSpacing: 1.8,
  );

  /// Corpo do horário no card do dia (MASTER: "18:00" com tinta de y498 a
  /// y520 — os algarismos medem 23px de altura, o que corresponde a um corpo
  /// de ~32px, o segundo maior da tela atrás apenas da data do cabeçalho).
  static const double cardTimeSize = 32.0;

  /// Largura do medidor de horário do card do dia, para o corpo da MASTER
  /// ("09:00" ocupa 77px de tinta em x141→x217; a coluna precisa de folga para
  /// o "às HH:MM" logo abaixo).
  static const double cardTimeWidth = 100.0;

  /// Corpo da linha "às HH:MM" (fim do compromisso) sob o horário de início —
  /// MASTER: tinta de 15px em y373 ("às 12:00").
  static const double cardTimeNoteSize = 19.0;

  static const TextStyle typoWordmark = TextStyle(
    fontSize: wordmarkSize,
    fontWeight: FontWeight.w600,
    color: textMuted,
    letterSpacing: 1.4,
  );

  static const TextStyle typoBody = TextStyle(
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: textSecondary,
  );

  static const TextStyle typoStatusBar = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textMuted,
  );

  // -------------------------------------------------------------------------
  // WCAG AA contrast notes (foreground / background)
  // -------------------------------------------------------------------------
  // - textSecondary #BEBEBE on surface #1E1E1E  -> ~8.7:1  AA (pass)
  // - textMuted    #8E8E8E on surface #1E1E1E  -> ~4.5:1  AA (pass, body/UI)
  // - textPrimary  #FFFFFF on surface #1E1E1E  -> ~15.8:1 AA (pass)
  // - interaction  #00E5FF on surface #1E1E1E  -> ~9.1:1  AA (pass, UI accent)
  // - onPrimaryAction #121212 on gold #D4AF37  -> ~9.0:1  AA (pass)
  // - statusProposal #FFC107 on surface        -> ~11.4:1 AA (pass, indicator)
  // - statusConfirmed #2E8B57 on surface       -> ~4.8:1  AA (pass, indicator/UI)
}
