import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import '../billing/models/invoice.dart';
import '../billing/models/invoice_status.dart';
import '../billing/providers/invoice_provider.dart';
import '../quotes/models/quote.dart';
import '../quotes/models/quote_status.dart';
import '../quotes/providers/quotes_provider.dart';
import '../quotes/utils/quote_money_display.dart';
import '../settings/providers/company_profile_provider.dart';
import '../settings/utils/company_profile_presenter.dart';
import 'dashboard_modules.dart';
import 'models/dashboard_operations_snapshot.dart';
import 'providers/dashboard_operations_provider.dart';
import 'widgets/dashboard_kpi_card.dart';
import 'widgets/dashboard_master_panels.dart';
import 'widgets/dashboard_mobile_overview.dart';
import 'widgets/dashboard_overview_panels.dart';
import 'widgets/dashboard_quick_actions.dart';
import 'widgets/dashboard_section_header.dart';
import 'widgets/dashboard_shortcut_card.dart';

/// Visão Geral do OPPER PRO.
///
/// Composição aprovada, SEM menu lateral (rota full-bleed do shell):
/// boas-vindas + logo, atalhos rápidos, módulos em grade de 4 colunas, resumo
/// do dia com os 10 indicadores existentes e painéis de próximos compromissos
/// e últimas atividades.
///
/// Somente apresentação: nenhum provider, consulta, cálculo, rota ou permissão
/// são criados ou alterados aqui.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const _maxContentWidth = 1600.0;
  static const _horizontalPadding = 28.0;
  static const _topPadding = 20.0;
  static const _sectionSpacing = 18.0;
  static const _gridSpacing = 10.0;

  /// Grade de Módulos — vãos medidos na referência aprovada (19 h / 13 v).
  /// Separados do `_gridSpacing` dos indicadores para não afetar o Resumo.
  static const _moduleSpacing = 18.0;
  static const _moduleRunSpacing = 13.0;
  static const _headerToCardsSpacing = 6.0;
  static const _bottomPanelGap = 16.0;

  /// Módulos: 4 colunas na composição aprovada, reduzindo com o espaço.
  int _moduleColumnCountForWidth(double width) {
    if (width >= 1000) return 4;
    if (width >= 760) return 3;
    if (width >= 520) return 2;
    return 1;
  }

  int _kpiColumnCountForWidth(double width) {
    if (width >= 1200) return 5;
    if (width >= 900) return 3;
    if (width >= 640) return 2;
    return 1;
  }

  double _contentWidthFor(double bodyWidth) {
    return (bodyWidth - (_horizontalPadding * 2)).clamp(0, _maxContentWidth);
  }

  double _cardWidthFor(double bodyWidth, int columnCount) {
    final contentWidth = _contentWidthFor(bodyWidth);
    final totalSpacing = _gridSpacing * (columnCount - 1);
    return (contentWidth - totalSpacing) / columnCount;
  }

  double _moduleWidthFor(double bodyWidth, int columnCount) {
    final contentWidth = _contentWidthFor(bodyWidth);
    final totalSpacing = _moduleSpacing * (columnCount - 1);
    return (contentWidth - totalSpacing) / columnCount;
  }

  void _onModuleTap(BuildContext context, DashboardModuleId id) {
    // Prefer go() for module switches to keep navigation shallow and fluid.
    switch (id) {
      case DashboardModuleId.clients:
        context.go(AppRoutes.clients);
      case DashboardModuleId.catalog:
        context.go(AppRoutes.catalog);
      case DashboardModuleId.quotes:
        context.go(AppRoutes.quotes);
      case DashboardModuleId.agenda:
        context.go(AppRoutes.agenda);
      case DashboardModuleId.financial:
        context.go(AppRoutes.financial);
      case DashboardModuleId.equipment:
        context.go(AppRoutes.equipment);
      case DashboardModuleId.team:
        context.go(AppRoutes.team);
      case DashboardModuleId.operations:
        context.go(AppRoutes.operationsLots);
      case DashboardModuleId.logistics:
        context.go(AppRoutes.vehicles);
      case DashboardModuleId.visualPreview:
        context.go(AppRoutes.visualPreview);
      case DashboardModuleId.contracts:
        context.go(AppRoutes.contracts);
      case DashboardModuleId.settings:
        context.go(AppRoutes.settings);
    }
  }

  /// Abre o fluxo oficial de criação já existente para cada atalho rápido.
  void _onQuickActionTap(BuildContext context, DashboardQuickAction action) {
    context.push(action.route);
  }

  /// CORPO DA REFERÊNCIA — uma dobra de 992px com a composição do master e,
  /// abaixo dela, a seção operacional já aprovada (atalhos, grade de módulos e
  /// resumo do dia). Nada da composição anterior é apagado: ela apenas deixa
  /// de disputar o primeiro ecrã com os painéis da referência.
  Widget _masterBody(
    BuildContext context, {
    required DashboardOperationsSnapshot snapshot,
    required List<Quote> quotes,
    required List<Invoice> invoices,
    required String companyLine,
  }) {
    final rows = _upcomingRows(quotes);
    return SingleChildScrollView(
      key: const Key('dashboard_operations_scroll'),
      padding: const EdgeInsets.fromLTRB(
        _horizontalPadding,
        _topPadding,
        _horizontalPadding,
        _horizontalPadding,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DashboardGreeting(companyLine: companyLine),
              const SizedBox(height: 16),
              _MasterKpiRow(snapshot: snapshot, quotes: quotes),
              const SizedBox(height: 14),
              _MasterChartsRow(
                snapshot: snapshot,
                quotes: quotes,
                invoices: invoices,
              ),
              if (rows.isNotEmpty) ...[
                const SizedBox(height: 14),
                DashboardUpcomingEventsTable(
                  rows: rows,
                  onSeeAll: () => context.push(AppRoutes.agenda),
                ),
              ],
              const SizedBox(height: 28),
              DashboardQuickActions(
                onActionTap: (action) => _onQuickActionTap(context, action),
              ),
              const SizedBox(height: _sectionSpacing),
              const DashboardSectionHeader(title: 'Módulos'),
              const SizedBox(height: _headerToCardsSpacing),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = _moduleColumnCountForWidth(
                    constraints.maxWidth,
                  );
                  return Wrap(
                    spacing: _moduleSpacing,
                    runSpacing: _moduleRunSpacing,
                    children: [
                      for (final module in dashboardModules)
                        SizedBox(
                          width: _moduleWidthFor(constraints.maxWidth, columns),
                          child: DashboardShortcutCard(
                            module: module,
                            onTap: () => _onModuleTap(context, module.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: _sectionSpacing),
              _DashboardOverviewBody(
                snapshot: snapshot,
                bodyWidth: MediaQuery.sizeOf(context).width,
                kpiColumns: _kpiColumnCountForWidth(
                  MediaQuery.sizeOf(context).width,
                ),
                cardWidthFor: _cardWidthFor,
                gridSpacing: _gridSpacing,
                panelGap: _bottomPanelGap,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// LINHAS DA TABELA "PRÓXIMOS EVENTOS" — orçamentos com data de evento, do
  /// mais próximo ao mais distante. Sem data futura, a tabela mostra os
  /// últimos eventos registrados (nunca inventa linha).
  List<DashboardUpcomingRow> _upcomingRows(List<Quote> quotes) {
    final today = DateTime.now();
    DateTime dayOf(DateTime value) =>
        DateTime(value.year, value.month, value.day);

    final dated =
        quotes
            .where(
              (quote) =>
                  quote.eventSnapshot.date != null &&
                  quote.status != QuoteStatus.draft &&
                  quote.status != QuoteStatus.cancelled,
            )
            .toList()
          ..sort(
            (a, b) => a.eventSnapshot.date!.compareTo(b.eventSnapshot.date!),
          );

    var selected = dated
        .where(
          (quote) => !dayOf(quote.eventSnapshot.date!).isBefore(dayOf(today)),
        )
        .take(5)
        .toList();
    if (selected.isEmpty && dated.isNotEmpty) {
      selected = dated.sublist(math.max(dated.length - 5, 0));
    }

    return [
      for (final quote in selected)
        DashboardUpcomingRow(
          title: (quote.eventSnapshot.name ?? '').trim().isEmpty
              ? 'Orçamento ${quote.number}'
              : quote.eventSnapshot.name!.trim(),
          client: quote.clientSnapshot.displayName,
          date: _shortDate(quote.eventSnapshot.date!),
          statusLabel: quote.status.label,
          statusColor: quote.status.color,
          value: QuoteMoneyDisplay.format(quote.totalCents),
        ),
    ];
  }

  static String _shortDate(DateTime value) {
    final day = value.day.toString().padLeft(2, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$day/$month';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(companyProfileProvider);
    final companyLine = profile == null
        ? 'Personalize sua empresa em Configurações'
        : CompanyProfilePresenter.displayName(profile);
    final operationsAsync = ref.watch(dashboardOperationsProvider);
    final quotes = ref.watch(quotesProvider);
    final invoices =
        ref.watch(invoiceProvider).asData?.value ?? const <Invoice>[];

    // A referência 03 (Home mobile) NÃO tem cabeçalho global: a marca abre a
    // tela. No desktop o cabeçalho permanece exatamente como aprovado.
    final isMobile =
        MediaQuery.sizeOf(context).width < DashboardMobileOverview.breakpoint;

    return Scaffold(
      appBar: isMobile
          ? null
          : const AppPageHeader(
              title: 'Visão Geral',
              centerTitle: true,
              bottom: _DashboardHeaderRule(),
            ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Atmosfera: no desktop, grafite profundo com halo dourado discreto;
          // no mobile, o preto cheio da prancha com a luz quente subindo da
          // barra inferior. Puramente decorativo (sem toque, sem dados).
          if (!isMobile) ...[
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF171511), AppColors.background],
                      stops: [0.0, 0.55],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: -300,
              left: 0,
              right: 0,
              height: 640,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, 0.35),
                      radius: 0.75,
                      colors: [
                        AppColors.primary.withValues(alpha: 0.09),
                        AppColors.primary.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ] else
            const Positioned.fill(child: IgnorePointer(child: _MobileCanvas())),
          LayoutBuilder(
            builder: (context, constraints) {
              // ── MOBILE (iPhone) ───────────────────────────────────────────
              // Abaixo do breakpoint, a composição aprovada de desktop colapsa
              // em 1 coluna e empilha 22 cards, jogando a agenda de hoje para
              // a 1,77ª tela. Aqui a MESMA informação é reorganizada por
              // prioridade de uso. Nenhum dado, rota ou regra é alterado.
              if (constraints.maxWidth < DashboardMobileOverview.breakpoint) {
                return operationsAsync.when(
                  data: (snapshot) => DashboardMobileOverview(
                    snapshot: snapshot,
                    companyLine: companyLine,
                  ),
                  loading: () => DashboardMobileOverview(
                    snapshot: DashboardOperationsSnapshot.empty,
                    companyLine: companyLine,
                  ),
                  error: (_, _) => Center(
                    child: Text(
                      'Não foi possível carregar a visão geral.',
                      style: AppTextStyles.bodyMedium.copyWith(
                        color: AppColors.error,
                      ),
                    ),
                  ),
                );
              }

              // ── DESKTOP / TABLET: composição da REFERÊNCIA OFICIAL ─────────
              // (`Dashboard premium de eventos em ouro e carvão`, 1585×992)
              // Saudação → 4 indicadores → Faturamento Mensal + Status dos
              // eventos → Próximos eventos. Nenhum atalho ou card novo.
              return operationsAsync.when(
                data: (snapshot) => _masterBody(
                  context,
                  snapshot: snapshot,
                  quotes: quotes,
                  invoices: invoices,
                  companyLine: companyLine,
                ),
                loading: () => _masterBody(
                  context,
                  snapshot: DashboardOperationsSnapshot.empty,
                  quotes: quotes,
                  invoices: invoices,
                  companyLine: companyLine,
                ),
                error: (_, _) => Center(
                  child: Text(
                    'Não foi possível carregar a visão geral.',
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.error,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Filete dourado curto sob o título centralizado do cabeçalho.
class _DashboardHeaderRule extends StatelessWidget
    implements PreferredSizeWidget {
  const _DashboardHeaderRule();

  @override
  Size get preferredSize => const Size.fromHeight(3);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 72,
        height: 2,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(1),
          gradient: LinearGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.0),
              AppColors.primary,
              AppColors.primary.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fundo do Painel mobile — o da prancha.
///
/// A referência é preta pura, sem véu grafite: o que dá o acabamento é a luz
/// quente que sobe da barra inferior (dourado a ~8% decaindo em 64 px) e o
/// vinheta que fecha os cantos. Nada disso toca em dados ou em toque.
class _MobileCanvas extends StatelessWidget {
  const _MobileCanvas();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              height: 64,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0x1FF1BF61), Color(0x00F1BF61)],
                  ),
                ),
              ),
            ),
          ),
          // Brilho de topo: 3% — o suficiente para a marca não flutuar no
          // vazio, sem clarear o preto da prancha.
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 180,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x0DF1BF61), Color(0x00F1BF61)],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Boas-vindas com a marca oficial completa e a empresa.
class _DashboardHero extends StatelessWidget {
  const _DashboardHero({required this.companyLine});

  final String companyLine;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Bem-vindo ao OPPER PRO',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Bem-vindo ao',
            style: AppTextStyles.titleSmall.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.6,
              color: AppColors.white.withValues(alpha: 0.66),
            ),
          ),
          const SizedBox(height: 4),
          // Logo da referência visual aprovada: emblema OPPER PRO à esquerda e
          // lettering + assinatura à direita, na mesma composição horizontal.
          // Usa exclusivamente os assets originais do projeto — nenhum
          // redesenho, recriação ou alteração de identidade visual.
          const _DashboardBrandLockup(
            key: Key('eventpro_brand_logo_dashboard'),
          ),
          const SizedBox(height: 6),
          Text(
            companyLine.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 2.6,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Marca oficial completa na composição horizontal da referência aprovada.
///
/// Usa o arquivo original aprovado — `opper_pro_lockup_glow.png`, cópia bit a
/// bit de `Logo com brilho.png` — que já traz, na ordem e nas proporções
/// corretas, o símbolo (anéis dourados), o lettering "OPPER PRO" e a assinatura
/// "INTELIGÊNCIA PARA EVENTOS", com o brilho original.
///
/// Nada é redesenhado, vetorizado ou recombinado. Como o arquivo tem fundo
/// preto e a visão geral usa fundo carvão, a marca é desenhada com
/// [BlendMode.screen]: o preto do arquivo desaparece e o brilho se soma ao
/// fundo, exatamente como na arte aprovada — sem caixa preta e sem alterar o
/// arquivo.
class _DashboardBrandLockup extends StatelessWidget {
  const _DashboardBrandLockup({super.key, this.width = _defaultWidth});

  /// Arquivo oficial completo da marca (símbolo + lettering + assinatura),
  /// cópia byte a byte do master aprovado por Marcelo
  /// (`Logo corporativo OPPER PRO em metal e ouro.png`, 2172x724).
  ///
  /// Mudança em relação ao asset anterior (`opper_pro_lockup_glow.png`): o
  /// master oficial traz o MESMO desenho, com o mesmo tom de ouro, porém sem
  /// a caixa retangular de fundo que o arquivo antigo carregava — o que
  /// dispensava compensações de blend e deixava um retângulo levemente mais
  /// claro sobre o fundo carvão da tela.
  static const String _lockupAsset =
      'assets/branding/opper_pro/opper_pro_lockup_oficial.png';

  /// Recorte do próprio arquivo (em pixels) que exclui apenas as margens
  /// vazias ao redor da arte. Nenhum pixel da marca é alterado.
  ///
  /// Recalculado para o master oficial: nele o conteúdo ocupa x=[305,1827] e
  /// y=[205,485]; o recorte adiciona a mesma folga proporcional do asset
  /// anterior (~52 px horizontais, ~25 px verticais).
  static const Rect _lockupCrop = Rect.fromLTRB(240, 180, 1900, 515);

  /// Largura da marca no hero, calibrada pela referência aprovada.
  ///
  /// Reduzida em 32,4% (716 -> 484) a pedido do Product Owner: a marca estava
  /// dominando o hero. O arquivo, o recorte, o blend e o posicionamento são os
  /// mesmos; apenas a largura de exibição muda, e a altura acompanha pela
  /// proporção do recorte (AspectRatio), preservando nitidez e leitura.
  ///
  /// No mobile a largura é reduzida ainda mais (190) para a marca não consumir
  /// a primeira tela — mesmo arquivo, mesmo recorte, mesmo blend.
  static const double _defaultWidth = 484;

  final double width;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: AspectRatio(
        aspectRatio: _lockupCrop.width / _lockupCrop.height,
        child: const _ScreenBlendAsset(_lockupAsset, src: _lockupCrop),
      ),
    );
  }
}

/// Desenha um asset com [BlendMode.screen], somando o brilho ao fundo.
///
/// O arquivo original é exibido sem qualquer edição: pixels pretos não alteram
/// o fundo e os claros mantêm o glow da arte aprovada.
class _ScreenBlendAsset extends StatefulWidget {
  const _ScreenBlendAsset(this.asset, {required this.src});

  final String asset;

  /// Região do arquivo que será exibida, em pixels da imagem.
  final Rect src;

  @override
  State<_ScreenBlendAsset> createState() => _ScreenBlendAssetState();
}

class _ScreenBlendAssetState extends State<_ScreenBlendAsset> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  AssetImage? _provider;
  ui.Image? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  void _resolve() {
    final provider = AssetImage(
      widget.asset,
      bundle: DefaultAssetBundle.of(context),
    );
    if (provider == _provider && _stream != null) {
      return;
    }
    _detach();
    _provider = provider;
    final listener = ImageStreamListener((info, _) {
      if (!mounted) {
        return;
      }
      setState(() => _image = info.image);
    }, onError: (_, _) {});
    _listener = listener;
    _stream = provider.resolve(createLocalImageConfiguration(context))
      ..addListener(listener);
  }

  void _detach() {
    final listener = _listener;
    if (listener != null) {
      _stream?.removeListener(listener);
    }
    _listener = null;
    _stream = null;
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) {
      return const SizedBox.expand();
    }
    return CustomPaint(
      painter: _ScreenBlendPainter(image, widget.src),
      size: Size.infinite,
    );
  }
}

class _ScreenBlendPainter extends CustomPainter {
  const _ScreenBlendPainter(this.image, this.src);

  final ui.Image image;
  final Rect src;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) {
      return;
    }
    final paint = Paint()
      ..blendMode = BlendMode.screen
      ..filterQuality = FilterQuality.medium
      ..isAntiAlias = true;
    canvas.drawImageRect(image, src, Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(_ScreenBlendPainter oldDelegate) =>
      oldDelegate.image != image || oldDelegate.src != src;
}

/// Faixa de abertura: boas-vindas à esquerda e atalhos rápidos à direita.
///
/// Em telas largas os atalhos ocupam a área à direita da marca — o espaço que
/// sobraria vazio — e, em telas estreitas, descem para baixo do hero.
/// Resumo do dia (10 indicadores) + painéis inferiores.
class _DashboardOverviewBody extends StatelessWidget {
  const _DashboardOverviewBody({
    required this.snapshot,
    required this.bodyWidth,
    required this.kpiColumns,
    required this.cardWidthFor,
    required this.gridSpacing,
    required this.panelGap,
  });

  final DashboardOperationsSnapshot snapshot;
  final double bodyWidth;
  final int kpiColumns;
  final double Function(double bodyWidth, int columnCount) cardWidthFor;
  final double gridSpacing;
  final double panelGap;

  @override
  Widget build(BuildContext context) {
    final kpiWidth = cardWidthFor(bodyWidth, kpiColumns);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const DashboardSectionHeader(title: 'Resumo do dia'),
        const SizedBox(height: _DashboardScreenSpacing.headerToCards),
        Wrap(
          key: const Key('dashboard_kpi_grid'),
          spacing: gridSpacing,
          runSpacing: gridSpacing,
          children: [
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_events_today'),
                label: 'Compromissos de hoje',
                value: '${snapshot.eventsToday.length}',
                icon: Icons.today_outlined,
                onTap: () => context.push(AppRoutes.agenda),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_events_week'),
                label: 'Compromissos da semana',
                value: '${snapshot.eventsThisWeek.length}',
                icon: Icons.date_range_outlined,
                onTap: () => context.push(AppRoutes.agenda),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_pending_quotes'),
                label: 'Orçamentos pendentes',
                value: '${snapshot.pendingQuotes.length}',
                icon: Icons.request_quote_outlined,
                onTap: () => context.push(AppRoutes.quotes),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_contracts_waiting'),
                label: 'Contratos aguardando assinatura',
                value: '${snapshot.contractsAwaitingSignature.length}',
                icon: Icons.draw_outlined,
                onTap: () => context.push(AppRoutes.contracts),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_issued_invoices'),
                label: 'Faturamentos emitidos',
                value: '${snapshot.issuedInvoices.length}',
                icon: Icons.receipt_long_outlined,
                onTap: () => context.push(AppRoutes.invoices),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_planned_revenue'),
                label: 'Receita prevista',
                value: QuoteMoneyDisplay.format(snapshot.plannedRevenueCents),
                icon: Icons.trending_up,
                onTap: () => context.push(AppRoutes.invoices),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_received_revenue'),
                label: 'Receita recebida',
                value: QuoteMoneyDisplay.format(snapshot.receivedRevenueCents),
                icon: Icons.payments_outlined,
                onTap: () => context.push(AppRoutes.financial),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_equipment_unavailable'),
                label: 'Equipamentos indisponíveis',
                value: '${snapshot.unavailableEquipmentCount}',
                icon: Icons.handyman_outlined,
                onTap: () => context.push(AppRoutes.equipment),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_team_unavailable'),
                label: 'Equipe indisponível',
                value: '${snapshot.unavailableTeamCount}',
                icon: Icons.groups_outlined,
                onTap: () => context.push(AppRoutes.team),
              ),
            ),
            SizedBox(
              width: kpiWidth,
              child: DashboardKpiCard(
                key: const Key('dashboard_kpi_vehicles_unavailable'),
                label: 'Veículos indisponíveis',
                value: '${snapshot.unavailableVehicleCount}',
                icon: Icons.local_shipping_outlined,
                onTap: () => context.push(AppRoutes.vehicles),
              ),
            ),
          ],
        ),
        const SizedBox(height: _DashboardScreenSpacing.sectionSpacing),
        _DashboardBottomPanels(snapshot: snapshot, gap: panelGap),
      ],
    );
  }
}

/// Painel inferior: próximos compromissos + últimas atividades.
///
/// Em telas largas divide a área em duas colunas; em telas estreitas empilha.
class _DashboardBottomPanels extends StatelessWidget {
  const _DashboardBottomPanels({required this.snapshot, required this.gap});

  final DashboardOperationsSnapshot snapshot;
  final double gap;

  static const _splitBreakpoint = 900.0;

  @override
  Widget build(BuildContext context) {
    final upcoming = DashboardUpcomingPanel(
      items: snapshot.upcomingEvents,
      onSeeAgenda: () => context.push(AppRoutes.agenda),
    );
    final activities = DashboardActivityPanel(items: snapshot.recentActivities);

    return LayoutBuilder(
      key: const Key('dashboard_bottom_panels'),
      builder: (context, constraints) {
        if (constraints.maxWidth < _splitBreakpoint) {
          return Column(
            children: [
              upcoming,
              SizedBox(height: gap),
              activities,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: upcoming),
            SizedBox(width: gap),
            Expanded(flex: 2, child: activities),
          ],
        );
      },
    );
  }
}

/// Espaçamentos internos do corpo inferior (evita depender de constantes
/// privadas da tela).
abstract class _DashboardScreenSpacing {
  static const double headerToCards = 6;
  static const double sectionSpacing = 18;
}

/// SAUDAÇÃO DA REFERÊNCIA — marca oficial + "Bem-vindo de volta" + resumo.
///
/// O master posiciona a marca na coluna de navegação; no shell do app a
/// navegação é global, então a marca abre a coluna de conteúdo, seguida da
/// saudação e da data — mesma hierarquia, sem duplicar o menu.
class _DashboardGreeting extends StatelessWidget {
  const _DashboardGreeting({required this.companyLine});

  final String companyLine;

  static const _weekdays = [
    'Segunda-feira',
    'Terça-feira',
    'Quarta-feira',
    'Quinta-feira',
    'Sexta-feira',
    'Sábado',
    'Domingo',
  ];
  static const _months = [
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

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final dateLine =
        '${_weekdays[now.weekday - 1]}, ${now.day} de ${_months[now.month - 1]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const _DashboardBrandLockup(
              key: Key('eventpro_brand_logo_dashboard'),
              width: 168,
            ),
            const Spacer(),
            Text(
              dateLine,
              style: AppTextStyles.caption.copyWith(
                fontSize: 10.5,
                letterSpacing: 0.6,
                color: AppColors.white.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Bem-vindo de volta',
                style: AppTextStyles.caption.copyWith(
                  fontFamily: 'Playfair Display',
                  fontSize: 27,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  color: AppColors.white.withValues(alpha: 0.95),
                ),
              ),
              TextSpan(
                text: ', $companyLine',
                style: AppTextStyles.caption.copyWith(
                  fontFamily: 'Playfair Display',
                  fontSize: 27,
                  fontWeight: FontWeight.w400,
                  letterSpacing: -0.2,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          'Aqui está o resumo do seu negócio hoje.',
          style: AppTextStyles.caption.copyWith(
            fontSize: 11,
            color: AppColors.white.withValues(alpha: 0.56),
          ),
        ),
      ],
    );
  }
}

/// QUATRO INDICADORES — os mesmos slots da referência, alimentados por dados
/// reais do snapshot operacional. Nenhuma taxa é fabricada: a conversão é
/// calculada sobre os orçamentos existentes.
class _MasterKpiRow extends StatelessWidget {
  const _MasterKpiRow({required this.snapshot, required this.quotes});

  final DashboardOperationsSnapshot snapshot;
  final List<Quote> quotes;

  @override
  Widget build(BuildContext context) {
    final decided = quotes
        .where(
          (quote) =>
              quote.status != QuoteStatus.draft &&
              quote.status != QuoteStatus.cancelled,
        )
        .toList();
    final approved = decided
        .where((quote) => quote.status == QuoteStatus.approved)
        .length;
    final conversion = decided.isEmpty
        ? 0
        : (approved / decided.length * 100).round();

    final cards = [
      _MasterMetricCard(
        key: const Key('dashboard_metric_revenue'),
        label: 'Faturamento do mês',
        value: QuoteMoneyDisplay.format(snapshot.receivedRevenueCents),
        caption: 'Receita recebida',
        icon: Icons.payments_outlined,
      ),
      _MasterMetricCard(
        key: const Key('dashboard_metric_open_quotes'),
        label: 'Orçamentos abertos',
        value: '${snapshot.pendingQuotes.length}',
        caption: 'Aguardando aprovação',
        icon: Icons.request_quote_outlined,
      ),
      _MasterMetricCard(
        key: const Key('dashboard_metric_confirmed_events'),
        label: 'Eventos na semana',
        value: '${snapshot.eventsThisWeek.length}',
        caption: 'Compromissos confirmados',
        icon: Icons.event_available_outlined,
      ),
      _MasterMetricCard(
        key: const Key('dashboard_metric_conversion'),
        label: 'Taxa de conversão',
        value: '$conversion%',
        caption: '$approved de ${decided.length} orçamentos',
        icon: Icons.insights_outlined,
      ),
    ];

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }
}

class _MasterMetricCard extends StatelessWidget {
  const _MasterMetricCard({
    super.key,
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.14)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E1B15), Color(0xFF151515)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.1,
                    color: AppColors.white.withValues(alpha: 0.62),
                  ),
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.primary.withValues(alpha: 0.13),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.24),
                  ),
                ),
                child: Icon(icon, size: 13, color: AppColors.primary),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 23,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: AppColors.white.withValues(alpha: 0.96),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption.copyWith(
              fontSize: 9.5,
              color: AppColors.white.withValues(alpha: 0.52),
            ),
          ),
        ],
      ),
    );
  }
}

/// FAIXA DE PAINÉIS — Faturamento Mensal (58%) + Status dos eventos (42%),
/// a proporção medida no master.
class _MasterChartsRow extends StatelessWidget {
  const _MasterChartsRow({
    required this.snapshot,
    required this.quotes,
    required this.invoices,
  });

  final DashboardOperationsSnapshot snapshot;
  final List<Quote> quotes;

  /// Todas as notas do período — o painel "Faturamento Mensal" considera
  /// faturamento EMITIDO e RECEBIDO, não só o status `issued`.
  final List<Invoice> invoices;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthly = <int, int>{};
    final series = invoices.isEmpty ? snapshot.issuedInvoices : invoices;
    for (final invoice in series) {
      final issued = invoice.issueDate;
      if (issued == null || issued.year != now.year) continue;
      if (invoice.status == InvoiceStatus.draft ||
          invoice.status == InvoiceStatus.cancelled ||
          invoice.status == InvoiceStatus.reversed) {
        continue;
      }
      monthly[issued.month] = (monthly[issued.month] ?? 0) + invoice.totalCents;
    }

    final confirmed = quotes
        .where((quote) => quote.status == QuoteStatus.approved)
        .length;
    final pending = quotes
        .where(
          (quote) =>
              quote.status == QuoteStatus.draft ||
              quote.status == QuoteStatus.sent,
        )
        .length;
    final cancelled = quotes
        .where(
          (quote) =>
              quote.status == QuoteStatus.rejected ||
              quote.status == QuoteStatus.cancelled,
        )
        .length;

    return SizedBox(
      height: 292,
      child: Row(
        children: [
          Expanded(
            flex: 58,
            child: DashboardRevenuePanel(monthlyCents: monthly, year: now.year),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 42,
            child: DashboardEventStatusPanel(
              slices: [
                DashboardStatusSlice(
                  label: 'Confirmados',
                  value: confirmed,
                  color: const Color(0xFFC9A227),
                ),
                DashboardStatusSlice(
                  label: 'Pendentes',
                  value: pending,
                  color: const Color(0xFF6E6A63),
                ),
                DashboardStatusSlice(
                  label: 'Cancelados',
                  value: cancelled,
                  color: const Color(0xFF8C3A31),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
