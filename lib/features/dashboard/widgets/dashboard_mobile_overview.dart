import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/navigation/app_shell.dart';
import '../../../core/theme/app_colors.dart';
import '../../agenda/models/agenda_occupancy.dart';
import '../../agenda/models/agenda_weather.dart';
import '../../agenda/providers/agenda_weather_provider.dart';
import '../../agenda/widgets/agenda_weather_location_dialog.dart';
import '../dashboard_modules.dart';
import '../models/dashboard_operations_snapshot.dart';
import 'dashboard_modules_grid.dart';
import 'dashboard_upcoming_events.dart';

/// Visão Geral — composição MOBILE (iPhone / Android).
///
/// FONTE DE VERDADE desta composição:
/// `Dashboard OPPER PRO em modo escuro.png` (941 × 1672 px; área útil da tela
/// em 897 × 1615 px, medida pixel a pixel).
///
/// A prancha foi reproduzida por medição, não por aproximação. A escala usada
/// é 897 px → 430 pt lógicos (fator 2,086 px/pt), a mesma do iPhone de projeto.
/// Cada número de [_Plate] abaixo é uma coordenada lida na imagem:
///
///   1. cabeçalho: menu (43 × 47) e sino (46 × 47) em caixa arredondada de
///      filete dourado, e o **lockup metálico oficial** centralizado em 207 pt;
///   2. saudação em duas linhas (serifa: "Boa noite," clara e o nome em
///      dourado) e o **cartão de clima** à direita, 152 × 86;
///   3. faixa "MÓDULOS" em caixa alta aberta (25,5 pt) com "Ver todos";
///   4. grade 3 × 2 de módulos, cartão de 125 × 128,5 e vão de 12;
///   5. **PRÓXIMOS COMPROMISSOS** compacto: 398 × 136,7, cabeçalho de 33 e
///      duas linhas de 50.
///
/// Somente apresentação: nenhum provider, consulta, cálculo, rota ou regra de
/// negócio é criado, alterado ou removido. Todos os módulos seguem acessíveis
/// pela barra inferior e pela gaveta do shell (índice completo).
class DashboardMobileOverview extends ConsumerStatefulWidget {
  const DashboardMobileOverview({
    super.key,
    required this.snapshot,
    required this.companyLine,
    this.greetingName,
  });

  final DashboardOperationsSnapshot snapshot;
  final String companyLine;

  /// Nome curto da saudação ("Marcelo"). Quando ausente, a composição deriva
  /// o primeiro termo de [companyLine] — mesmo critério de antes.
  final String? greetingName;

  /// Limite abaixo do qual a composição mobile é usada.
  static const double breakpoint = 700.0;

  @override
  ConsumerState<DashboardMobileOverview> createState() =>
      _DashboardMobileOverviewState();
}

class _DashboardMobileOverviewState
    extends ConsumerState<DashboardMobileOverview> {
  @override
  Widget build(BuildContext context) {
    final s = widget.snapshot;
    final mq = MediaQuery.of(context);
    final topInset = mq.viewPadding.top;
    final now = DateTime.now();

    // SEM folga elástica: a prancha é uma composição de altura fixa e os
    // intervalos entre blocos são os medidos nela. O que sobra de altura em um
    // iPhone mais alto fica no FIM da tela — nada é esticado nem centralizado.
    //
    // Topo: no aparelho a área segura manda (o conteúdo nunca invade a barra
    // de status). Onde não há área segura — harness de evidência, janela sem
    // notch — vale a folga da prancha.
    final topPad = topInset > _Plate.topSlack ? topInset : _Plate.topSlack;

    return ListView(
      key: const Key('dashboard_mobile_scroll'),
      padding: EdgeInsets.fromLTRB(
        _Plate.hPad,
        topPad,
        _Plate.hPad,
        _Plate.bottomSlack,
      ),
      children: [
        // 1 — CABEÇALHO ------------------------------------------------------
        const _BrandHeader(),
        const SizedBox(height: _Plate.gapBrand),

        // 2 — SAUDAÇÃO + CLIMA -----------------------------------------------
        _GreetingBlock(
          name: widget.greetingName,
          fallbackName: widget.companyLine,
          date: now,
        ),

        // 3 — MÓDULOS ---------------------------------------------------------
        const SizedBox(height: _Plate.gapModules),
        const _SectionLabel(
          'MÓDULOS',
          actionLabel: 'Ver todos',
        ),
        const SizedBox(height: _Plate.gapHeading),
        DashboardModulesGrid(modules: _moduleEntries(context)),

        // 4 — PRÓXIMOS COMPROMISSOS -------------------------------------------
        const SizedBox(height: _Plate.gapUpcoming),
        DashboardUpcomingEvents(
          events: _upcoming(s),
          onOpenAgenda: () => context.go(AppRoutes.agenda),
        ),
      ],
    );
  }

  /// Os seis módulos da prancha, com as rotas REAIS do app e as CORES medidas
  /// na referência: Clientes azul, Catálogo dourado, Orçamentos verde,
  /// Contratos roxo, Agenda azul, Financeiro dourado. Ordem fixa.
  ///
  /// TEXTO: `label` e `description` vêm de [dashboardModules] — a fonte única
  /// aprovada pela diretriz de módulos. O que continua local é a APRESENTAÇÃO:
  /// o `IconData` da grade mobile (os glifos de `AppIconGlyph` são desenhados
  /// por `CustomPainter`, não são `IconData`), a cor de cada cartão, a rota e a
  /// ordem da prancha. Assim a tela não pode mais divergir da copy aprovada.
  List<DashboardModuleEntry> _moduleEntries(BuildContext context) => [
    _moduleEntry(
      DashboardModuleId.clients,
      // Referência oficial: Clientes é representado por MAIS DE UMA pessoa
      // (dois contatos), não por um único avatar. O glifo é o mesmo da
      // prancha aprovada — não trocar por `person_outline`.
      icon: Icons.people_outline,
      color: const Color(0xFF04AEFC),
      onTap: () => context.go(AppRoutes.clients),
    ),
    _moduleEntry(
      DashboardModuleId.catalog,
      icon: Icons.inventory_2_outlined,
      color: const Color(0xFFFDDE7A),
      onTap: () => context.go(AppRoutes.catalog),
    ),
    _moduleEntry(
      DashboardModuleId.quotes,
      icon: Icons.description_outlined,
      color: const Color(0xFF14F8B0),
      onTap: () => context.go(AppRoutes.quotes),
    ),
    _moduleEntry(
      DashboardModuleId.contracts,
      icon: Icons.draw_outlined,
      color: const Color(0xFFBE4EF9),
      onTap: () => context.go(AppRoutes.contracts),
    ),
    _moduleEntry(
      DashboardModuleId.agenda,
      icon: Icons.calendar_today_outlined,
      color: const Color(0xFF0EAFF8),
      onTap: () => context.go(AppRoutes.agenda),
    ),
    _moduleEntry(
      DashboardModuleId.financial,
      icon: Icons.account_balance_wallet_outlined,
      color: const Color(0xFFFDE27E),
      onTap: () => context.go(AppRoutes.financial),
    ),
  ];

  /// Monta o cartão combinando a copy aprovada (por id) com a apresentação
  /// local. Nenhum texto é escrito aqui.
  static DashboardModuleEntry _moduleEntry(
    DashboardModuleId id, {
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final module = dashboardModules.firstWhere((entry) => entry.id == id);
    return DashboardModuleEntry(
      label: module.title,
      description: module.description,
      icon: icon,
      color: color,
      onTap: onTap,
    );
  }

  /// Compromissos do bloco "Próximos".
  ///
  /// Fonte única: a lista real de próximos eventos do snapshot. Quando ela
  /// ainda não tem nada (dia único, base recém-criada), cai nos compromissos
  /// de hoje — que também são dados reais. Nada é fabricado.
  static List<AgendaOccupancy> _upcoming(DashboardOperationsSnapshot s) =>
      s.upcomingEvents.isNotEmpty ? s.upcomingEvents : s.eventsToday;
}

// ─────────────────────────────────────────────────────────────────────────────
// Medidas e cores — tiradas da prancha, não estimadas
// ─────────────────────────────────────────────────────────────────────────────

/// Geometria lida na referência oficial `Dashboard OPPER PRO em modo escuro`.
///
/// A área útil medida é 897 × 1615 px. Dividindo por 2,086 (897 → 430 lógicos)
/// saem todos os números abaixo. Com os mesmos números em um só lugar, a
/// conferência visual deixa de depender de "ajuste a olho".
class _Plate {
  const _Plate._();

  /// Margem lateral: o cartão nasce em x = 59 e a tela em x = 22 → 37 px, ou
  /// **16 lógicos** (a média das duas margens da prancha).
  static const double hPad = 16;

  /// Folga da prancha no topo quando não há área segura (harness).
  static const double topSlack = 12;

  /// Folga no fim da composição.
  static const double bottomSlack = 16;

  /// Cabeçalho: menu/sino de 44 × 44 e lockup de 207 × 69.
  static const double headerActionSize = 44;
  static const double headerBox = 44;
  static const double headerRadius = 12;

  /// Lockup metálico oficial — geometria da ARTE, não do arquivo.
  ///
  /// O PNG oficial tem 2172 × 724 e é quase todo margem escura: a arte ocupa
  /// x 162..1998 (1837 px) e y 171..506 (335 px). A arte sai em **172 de
  /// largura** — proporcional à prancha (430 de 941) e mais discreta que a
  /// leitura anterior, como pedido. A caixa do arquivo fica em 172 / 0,8457 =
  /// **203,4 × 67,8**, mantendo a proporção original do arquivo.
  ///
  /// A arte está 23,5 px acima do centro do arquivo, então a caixa desce
  /// 2,2 para a arte ficar centrada na linha dos botões. Nada é recortado,
  /// redesenhado ou reescalado em proporção: só a caixa é posicionada.
  static const double logoBoxWidth = 203.4;
  static const double logoBoxHeight = 67.8;
  static const double logoArtShiftY = 2.2;

  /// O arquivo oficial não tem transparência: o fundo é um preto "levantado"
  /// (~8/255) que desenharia um retângulo sobre o preto cheio da Home. Este
  /// deslocamento apara só o pé do preto — o metal (150–250) fica intacto e o
  /// desenho não muda.
  static const ColorFilter logoBackgroundCrush = ColorFilter.matrix([
    1, 0, 0, 0, -10, //
    0, 1, 0, 0, -10, //
    0, 0, 1, 0, -10, //
    0, 0, 0, 1, 0, //
  ]);

  /// Vão entre o cabeçalho e a saudação.
  ///
  /// Medido da base da ARTE do lockup (89) até o topo do clima (128.5) na
  /// prancha: 39.5. O lockup é montado com a arte centrada nos 44 do
  /// cabeçalho, então a folga do widget cobre 17 da arte e 22.5 de vão.
  static const double gapBrand = 36;

  /// Clima: 314 × 180 px medidos = 152 × 86 lógicos, raio 20.
  static const double weatherWidth = 152;
  static const double weatherHeight = 86;
  static const double weatherRadius = 20;

  /// Vão entre a saudação e a faixa "MÓDULOS" — 15.8 na prancha, descontada a
  /// folga intrínseca da linha do rótulo.
  static const double gapModules = 8;

  /// Vão entre a faixa e a grade — 15.3 na prancha.
  static const double gapHeading = 9;

  /// Vão entre a grade e "Próximos compromissos".
  static const double gapUpcoming = 14;
}

/// Cores amostradas diretamente no PNG oficial.
class _Ink {
  const _Ink._();

  /// Dourado do nome, do clima e das ações: #F1BF61.
  static const Color gold = Color(0xFFF1BF61);

  /// Dourado das ações curtas ("Ver todos"): champanhe, um passo abaixo do
  /// ouro da identidade — informa sem acender.
  static const Color goldAction = AppColors.goldMuted;

  /// Preenchimento do cartão: #0A0A0A medido no interior dos blocos.
  static const Color cardFill = Color(0xFF0A0A0A);

  /// Filete NEUTRO do cartão (o dourado é detalhe de identidade, não moldura).
  static const Color edgeNeutral = AppColors.hairline;
  static const Color edgeNeutralDim = AppColors.hairlineDim;

  /// Filete das caixas do cabeçalho (menu/sino): grafite quente, discreto.
  static const Color edgeControl = AppColors.hairlineWarm;
}

/// Moldura dos cartões da prancha: preenchimento chapado quase preto e filete
/// NEUTRO de 1 px que varia de tom — sem dourado na borda.
class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.child,
    this.radius = 18,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final double radius;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _Ink.cardFill,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: CustomPaint(
        painter: _CardHairlinePainter(radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Filete neutro de 1 px: mais claro no topo e apagando na base — o relevo do
/// cartão sem o brilho dourado que a primeira versão tinha.
class _CardHairlinePainter extends CustomPainter {
  const _CardHairlinePainter(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _Ink.edgeNeutral,
          _Ink.edgeNeutralDim,
          Color(0xFF333335),
        ],
        stops: [0, 0.55, 1],
      ).createShader(rect);
    canvas.drawRRect(rrect, paint);
  }

  @override
  bool shouldRepaint(_CardHairlinePainter oldDelegate) =>
      oldDelegate.radius != radius;
}

// ─────────────────────────────────────────────────────────────────────────────
// 1 — Marca oficial
// ─────────────────────────────────────────────────────────────────────────────

/// Cabeçalho da prancha: menu à esquerda, **lockup metálico oficial** no
/// centro e sino à direita.
///
/// O arquivo é o original da Mesa (`Logo metálico OPPERPRO com engrenagem
/// dourada.png`), embarcado byte a byte em
/// `assets/branding/opper_pro/opper_pro_lockup_metal.png`. Nada é recortado,
/// redesenhado, recolorido ou recomposto.
class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final rowWidth = constraints.maxWidth;
        return SizedBox(
          height: _Plate.headerActionSize,
          child: Stack(
            // A marca é mais alta que a linha de 44: a caixa do arquivo
            // carrega margem preta acima e abaixo da arte. O transbordo é
            // PINTADO, nunca cortado.
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: _HeaderAction(
                  key: const Key('dashboard_mobile_menu'),
                  glyph: Icons.menu_rounded,
                  label: 'Abrir menu',
                  onTap: () {
                    final shellAction = AppShell.menuActionOf(context);
                    if (shellAction != null) {
                      shellAction();
                      return;
                    }
                    Scaffold.maybeOf(context)?.openDrawer();
                  },
                ),
              ),
              // A marca fica EXATAMENTE no centro da linha (entre o menu e o
              // sino), com a arte no tamanho da prancha e sem nada por cima.
              // O `Positioned` não recebe as 44 da linha: a caixa usa a altura
              // real do arquivo e transborda apenas margem preta.
              Positioned(
                left: (rowWidth - _Plate.logoBoxWidth) / 2,
                top:
                    (_Plate.headerActionSize - _Plate.logoBoxHeight) / 2 +
                    _Plate.logoArtShiftY,
                width: _Plate.logoBoxWidth,
                height: _Plate.logoBoxHeight,
                child: Semantics(
                  header: true,
                  label: 'OPPER PRO — INTELIGÊNCIA PARA EVENTOS',
                  child: ColorFiltered(
                    colorFilter: _Plate.logoBackgroundCrush,
                    child: Image.asset(
                      'assets/branding/opper_pro/opper_pro_lockup_metal.png',
                      key: const Key('eventpro_brand_logo_dashboard'),
                      width: _Plate.logoBoxWidth,
                      height: _Plate.logoBoxHeight,
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.high,
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: const _HeaderBell(),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Sino de mensagens/notificações — caixa de 44 × 44 com filete dourado.
///
/// A ação é a funcionalidade que JÁ existe: a caixa de mensagens do WhatsApp
/// (`AppRoutes.whatsapp`). Nada é criado aqui.
class _HeaderBell extends StatelessWidget {
  const _HeaderBell();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Mensagens e notificações',
      child: InkResponse(
        key: const Key('dashboard_mobile_notifications'),
        onTap: () => context.go(AppRoutes.whatsapp),
        radius: _Plate.headerActionSize / 2,
        // Caixa TIGHT de 44: sem isto o `Center` interno estica para a linha
        // inteira e a caixa do sino acaba desenhada no meio — por cima da
        // marca. A `Align` do cabeçalho encosta este 44 à direita.
        child: SizedBox(
          width: _Plate.headerActionSize,
          height: _Plate.headerActionSize,
          child: Container(
            width: _Plate.headerBox,
            height: _Plate.headerBox,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_Plate.headerRadius),
              border: Border.all(
                color: _Ink.edgeControl.withValues(alpha: 0.85),
              ),
            ),
            child: const Icon(
              Icons.notifications_none_rounded,
              size: 21,
              color: Color(0xFFE8E4DA),
            ),
          ),
        ),
      ),
    );
  }
}

/// Controle do cabeçalho (menu). Executa navegação que JÁ existe: abre a
/// gaveta do shell.
class _HeaderAction extends StatelessWidget {
  const _HeaderAction({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
  });

  final IconData glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: _Plate.headerActionSize / 2,
        child: SizedBox(
          width: _Plate.headerActionSize,
          height: _Plate.headerActionSize,
          child: Center(
            child: Container(
              width: _Plate.headerBox,
              height: _Plate.headerBox,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_Plate.headerRadius),
                border: Border.all(
                  color: _Ink.edgeControl.withValues(alpha: 0.85),
                ),
              ),
              child: Icon(
                glyph,
                size: 20,
                color: AppColors.white.withValues(alpha: 0.92),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2 — Saudação e clima
// ─────────────────────────────────────────────────────────────────────────────

class _GreetingBlock extends StatelessWidget {
  const _GreetingBlock({
    required this.name,
    required this.fallbackName,
    required this.date,
  });

  /// Família da ASSINATURA PESSOAL: aplicada só ao primeiro nome da saudação.
  ///
  /// A prancha oficial escreve o nome em geométrica sem serifa — "a" de um
  /// andar, "o"/"e" circulares, "R" de perna reta, peso regular, entreletra
  /// quase neutra. Questrial é a livre que reproduz essa construção (Orbitron,
  /// tentativa anterior, é quadrada e pesada demais: não é a da referência).
  ///
  /// O escopo continua fechado por decisão do PO: a Home inteira segue em
  /// Inter; só o nome usa esta família.
  static const String signatureFamily = 'Questrial';

  /// Nome curto vindo do perfil (representante legal ou nome fantasia).
  final String? name;

  /// Nome fantasia da empresa, usado quando [name] é um rótulo de exemplo.
  final String fallbackName;

  final DateTime date;

  String get _greeting {
    final hour = date.hour;
    if (hour >= 5 && hour < 12) return 'Bom dia';
    if (hour >= 12 && hour < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  /// Rótulos de exemplo do cadastro/produto demo — nunca são nome de gente.
  static const List<String> _placeholders = [
    'representante',
    'personalize',
    'dados',
    'demonstracao',
    'demonstração',
    'demo',
    'exemplo',
    'usuario',
    'usuário',
    'cliente',
    'empresa',
    'teste',
  ];

  static bool _isPlaceholder(String word) {
    final low = word.toLowerCase();
    return _placeholders.any(low.startsWith);
  }

  /// Primeiro nome exibido na linha dourada.
  ///
  /// A ordem é: nome do perfil → nome fantasia. Rótulos de exemplo
  /// ("Representante Demonstração") são pulados: a Home nunca saúda o
  /// placeholder. Sem nenhum nome real, a saudação aparece só com o horário.
  String get _firstName {
    for (final candidate in [name, fallbackName]) {
      final raw = candidate?.trim() ?? '';
      if (raw.isEmpty) continue;
      final first = raw.split(RegExp(r'\s+')).first;
      if (first.isEmpty || _isPlaceholder(first)) continue;
      final lower = first.toLowerCase();
      return '${lower[0].toUpperCase()}${lower.substring(1)}';
    }
    return '';
  }

  /// Data por extenso da prancha: "Quarta-feira, 28 de outubro".
  static String _longDate(DateTime date) {
    const weekdays = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    const months = [
      'janeiro',
      'fevereiro',
      'março',
      'abril',
      'maio',
      'junho',
      'julho',
      'agosto',
      'setembro',
      'outubro',
      'novembro',
      'dezembro',
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} de '
        '${months[date.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // "Boa noite," — 25,5 pt na prancha (tinta de 46 px), na
              // tipografia geométrica aprovada. Nada de serifa.
              Text(
                '$_greeting,',
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  height: 1.12,
                  letterSpacing: -0.2,
                  color: AppColors.white.withValues(alpha: 0.93),
                ),
              ),
              if (_firstName.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '$_firstName.',
                        maxLines: 1,
                        softWrap: false,
                        // ÚNICO ponto da Home com a assinatura pessoal:
                        // "Bom dia," continua em Inter (fonte limpa), o NOME
                        // usa Questrial — a geométrica da prancha. Escopo
                        // fechado de propósito: nada de módulos, clima,
                        // compromissos ou navegação herdam esta família.
                        //
                        // 31 pt deixa a caixa alta do nome ~1,13× a do
                        // "Bom dia," — a mesma proporção medida na prancha.
                        // Peso 400 e entreletra curta são os da referência.
                        style: const TextStyle(
                          fontFamily: _GreetingBlock.signatureFamily,
                          fontSize: 31,
                          fontWeight: FontWeight.w400,
                          height: 1.0,
                          letterSpacing: 0.2,
                          color: _Ink.gold,
                        ),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _longDate(date),
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    height: 1.2,
                    color: AppColors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        const _WeatherCard(width: _Plate.weatherWidth),
      ],
    );
  }
}

/// Cartão de clima da prancha — temperatura, cidade e condição, do serviço
/// REAL da Agenda.
///
/// Nada é fabricado: sem leitura, o cartão mantém a moldura e declara a
/// indisponibilidade, em vez de exibir um número inventado. Tocar abre o
/// seletor de local já existente.
class _WeatherCard extends ConsumerWidget {
  const _WeatherCard({required this.width});

  /// Largura FIXA do cartão — 152 lógicos na prancha.
  final double width;

  static IconData _glyph(AgendaWeatherCondition condition) =>
      switch (condition) {
        AgendaWeatherCondition.clear => Icons.wb_sunny_rounded,
        AgendaWeatherCondition.partlyCloudy => Icons.wb_cloudy_rounded,
        AgendaWeatherCondition.cloudy => Icons.cloud_rounded,
        AgendaWeatherCondition.rain => Icons.grain_rounded,
        AgendaWeatherCondition.storm => Icons.flash_on_rounded,
        AgendaWeatherCondition.snow => Icons.ac_unit_rounded,
        AgendaWeatherCondition.fog => Icons.blur_on_rounded,
        AgendaWeatherCondition.unknown => Icons.wb_cloudy_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weather = ref.watch(agendaWeatherProvider);
    final snapshot = weather.value?.snapshot;
    final loading = weather.isLoading && !weather.hasValue;

    final hasReading = snapshot != null;
    final semantics = hasReading
        ? '${snapshot.temperatureC} graus, ${snapshot.condition.label}, '
              '${snapshot.locationLabel}. Toque para alterar o local.'
        : 'Clima sem leitura. Toque para escolher o local.';

    return Semantics(
      button: true,
      label: semantics,
      child: GestureDetector(
        key: const Key('dashboard_mobile_weather'),
        onTap: () => showAgendaWeatherLocationDialog(context, ref),
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: width,
          height: _Plate.weatherHeight,
          child: _CardFrame(
            radius: _Plate.weatherRadius,
            padding: const EdgeInsets.fromLTRB(12, 0, 10, 0),
            child: hasReading
                ? _WeatherReading(
                    snapshot: snapshot,
                    glyph: _glyph(snapshot.condition),
                  )
                : _WeatherPrompt(loading: loading),
          ),
        ),
      ),
    );
  }
}

/// Leitura disponível: ícone dourado à esquerda; temperatura, cidade e
/// condição empilhadas à direita — a composição do cartão da referência.
class _WeatherReading extends StatelessWidget {
  const _WeatherReading({required this.snapshot, required this.glyph});

  final AgendaWeatherSnapshot snapshot;
  final IconData glyph;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // Ícone climático: 66 px na prancha = 32 lógicos.
        Icon(glyph, size: 32, color: const Color(0xFFF2D59A)),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Temperatura: tinta de 50 px = 33 lógicos.
              Text(
                '${snapshot.temperatureC}°',
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 33,
                  fontWeight: FontWeight.w600,
                  height: 1.0,
                  letterSpacing: -1.4,
                  color: AppColors.white.withValues(alpha: 0.97),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  snapshot.locationLabel,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                    color: AppColors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  snapshot.condition.label,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 10.5,
                    fontWeight: FontWeight.w400,
                    height: 1.15,
                    color: AppColors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Sem leitura: ícone e convite para definir o local, na mesma moldura.
class _WeatherPrompt extends StatelessWidget {
  const _WeatherPrompt({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          loading ? Icons.cloud_queue_rounded : Icons.place_outlined,
          size: 22,
          color: _Ink.gold.withValues(alpha: loading ? 0.45 : 0.9),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            loading ? 'Previsão…' : 'Definir local',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
              height: 1.15,
              color: _Ink.gold.withValues(alpha: loading ? 0.55 : 0.95),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Faixa de seção + ação curta
// ─────────────────────────────────────────────────────────────────────────────

/// "MÓDULOS" — caixa alta aberta, 25,5 pt, com "Ver todos" dourado à direita.
///
/// É a linguagem tipográfica da prancha: título em caixa alta com entreletra
/// ampla e peso semibold; o texto funcional continua em caixa de frase.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.title, {this.actionLabel});

  final String title;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    final hasAction = actionLabel != null;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Inter',
              // 25,5 → 20: ~22% menor, como pedido. Mesma fonte, peso, cor,
              // posição e alinhamento.
              fontSize: 20,
              fontWeight: FontWeight.w600,
              letterSpacing: 2.2,
              height: 1.05,
              color: AppColors.white.withValues(alpha: 0.97),
            ),
          ),
        ),
        if (hasAction)
          GestureDetector(
            // A ação é a que JÁ existe: a gaveta do shell, com o índice
            // completo dos módulos.
            onTap: AppShell.menuActionOf(context),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.only(left: 8, top: 4, bottom: 4),
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                  color: _Ink.goldAction,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
