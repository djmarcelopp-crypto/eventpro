import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_page_header.dart';
import '../quotes/utils/quote_money_display.dart';
import '../settings/providers/company_profile_provider.dart';
import '../settings/utils/company_profile_presenter.dart';
import 'dashboard_modules.dart';
import 'models/dashboard_operations_snapshot.dart';
import 'providers/dashboard_operations_provider.dart';
import 'widgets/dashboard_kpi_card.dart';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(companyProfileProvider);
    final companyLine = profile == null
        ? 'Personalize sua empresa em Configurações'
        : CompanyProfilePresenter.displayName(profile);
    final operationsAsync = ref.watch(dashboardOperationsProvider);

    return Scaffold(
      appBar: const AppPageHeader(
        title: 'Visão Geral',
        centerTitle: true,
        bottom: _DashboardHeaderRule(),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Atmosfera premium: grafite profundo com halo dourado discreto.
          // Puramente decorativo (sem toque, sem dados).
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
                    brandLockup: const _DashboardBrandLockup(
                      key: Key('eventpro_brand_logo_dashboard'),
                      width: 190,
                    ),
                  ),
                  loading: () => DashboardMobileOverview(
                    snapshot: DashboardOperationsSnapshot.empty,
                    companyLine: companyLine,
                    brandLockup: const _DashboardBrandLockup(
                      key: Key('eventpro_brand_logo_dashboard'),
                      width: 190,
                    ),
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

              // ── DESKTOP / TABLET: composição aprovada, inalterada ─────────
              final moduleColumns = _moduleColumnCountForWidth(
                constraints.maxWidth,
              );
              final kpiColumns = _kpiColumnCountForWidth(constraints.maxWidth);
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
                    constraints: const BoxConstraints(
                      maxWidth: _maxContentWidth,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DashboardHero(companyLine: companyLine),
                        const SizedBox(height: _sectionSpacing),
                        DashboardQuickActions(
                          onActionTap: (action) =>
                              _onQuickActionTap(context, action),
                        ),
                        const SizedBox(height: _sectionSpacing),
                        const DashboardSectionHeader(title: 'Módulos'),
                        const SizedBox(height: _headerToCardsSpacing),
                        Wrap(
                          spacing: _moduleSpacing,
                          runSpacing: _moduleRunSpacing,
                          children: [
                            for (final module in dashboardModules)
                              SizedBox(
                                width: _moduleWidthFor(
                                  constraints.maxWidth,
                                  moduleColumns,
                                ),
                                child: DashboardShortcutCard(
                                  module: module,
                                  onTap: () => _onModuleTap(context, module.id),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: _sectionSpacing),
                        operationsAsync.when(
                          data: (snapshot) => _DashboardOverviewBody(
                            snapshot: snapshot,
                            bodyWidth: constraints.maxWidth,
                            kpiColumns: kpiColumns,
                            cardWidthFor: _cardWidthFor,
                            gridSpacing: _gridSpacing,
                            panelGap: _bottomPanelGap,
                          ),
                          loading: () => _DashboardOverviewBody(
                            snapshot: DashboardOperationsSnapshot.empty,
                            bodyWidth: constraints.maxWidth,
                            kpiColumns: kpiColumns,
                            cardWidthFor: _cardWidthFor,
                            gridSpacing: _gridSpacing,
                            panelGap: _bottomPanelGap,
                          ),
                          error: (_, _) => Text(
                            'Não foi possível carregar a visão geral.',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                        ),
                      ],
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
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) {
          return;
        }
        setState(() => _image = info.image);
      },
      onError: (_, _) {},
    );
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
