import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../settings/providers/company_profile_provider.dart';
import 'agenda_block_feedback.dart';
import 'agendapro_tokens.dart';
import 'models/agenda_block.dart';
import 'models/agenda_occupancy.dart';
import 'new_agenda_block_screen.dart';
import 'providers/agenda_block_clock_provider.dart';
import 'providers/agenda_blocks_provider.dart';
import 'providers/agenda_occupancy_provider.dart';
import 'providers/agendapro_demo_provider.dart';
import 'providers/agendapro_view_state_provider.dart';
import 'utils/agenda_calendar_builder.dart';
import 'utils/agenda_occupancy_presenter.dart';
import 'utils/agenda_operator_initials.dart';
import 'utils/agenda_upcoming_events.dart';
import 'widgets/agenda_ambient_rings.dart';
import 'widgets/agenda_empty_state.dart';
import 'widgets/agenda_list_view.dart';
import 'widgets/agenda_mobile_day_view.dart';
import 'widgets/agenda_mobile_month_view.dart';
import 'widgets/agenda_mobile_week_view.dart';
import 'widgets/agenda_month_view.dart';
import 'widgets/agenda_notebook_day_panel.dart';
import 'widgets/agenda_scope_controls.dart';
import 'widgets/agenda_occupancy_detail_sheet.dart';
import 'widgets/agenda_top_bar.dart';
import 'widgets/agenda_upcoming_events_card.dart';
import 'widgets/agenda_view_mode_toggle.dart';
import 'widgets/agenda_weather_card.dart';
import 'widgets/agenda_week_view.dart';

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  static const _maxContentWidth = 1840.0;

  /// MASTER REFERENCE — CAIXA DE CONTEÚDO medida em `Mockup da Agenda OPPER PRO.png`
  /// (1586×992): o conteúdo começa em x46 e termina em x1553 (1507px) e vai de
  /// y14 a y971 (957px).
  ///
  /// A caixa é limitada em LARGURA (1560px) para não esticar as colunas numa
  /// janela muito larga; a ALTURA acompanha a janela (a composição é fluida e
  /// os dois painéis fecham na mesma linha de base).

  /// RECOMPOSIÇÃO VISUAL — composição da referência aprovada
  /// ("Agenda Inteligente em Preto e Dourado"):
  ///
  ///   ESQUERDA (estreita) → CALENDÁRIO mensal, CLIMA, PRÓXIMOS EVENTOS
  ///   DIREITA  (larga)    → FOLHA DO DIA em caderno preto com argolas
  ///
  /// A divisão vive em [_notebookSplitFor]; abaixo de [_wideBreakpoint] a tela
  /// empilha e rola como página.

  Future<void> _openNewBlock() async {
    final created = await _pushNewBlockRoute();

    if (created == null || !mounted) {
      return;
    }

    // PLAY CORREÇÃO §3 — o novo compromisso aparece IMEDIATAMENTE no seu dia
    // correto: foca a data retornada pelo formulário e garante a vista Dia.
    _ctrl().selectDay(created.start);
    if (_view().visibleMonth.year != created.start.year ||
        _view().visibleMonth.month != created.start.month) {
      _ctrl().setVisibleMonth(created.start);
    }
    if (_view().viewMode != AgendaViewMode.day) {
      _ctrl().setViewMode(AgendaViewMode.day);
    }
    // VISIBILIDADE do que acabou de ser criado: OPERAÇÃO oculta compromissos
    // pessoais (LIFE). Criar um compromisso LIFE com a tela em OPERAÇÃO gravava
    // no banco e NÃO aparecia em lugar nenhum — parecia que a criação havia
    // falhado. A Agenda acompanha o escopo salvo nesse único caso (o usuário
    // vê o que criou e pode voltar para OPERAÇÃO com um clique). O filtro em si
    // continua intacto.
    if (created.scope == AgendaOccupancyScope.personal &&
        _view().scope != AgendaScope.life) {
      _ctrl().setScope(AgendaScope.life);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      AgendaBlockFeedbackPresenter.showSnackBar(AgendaBlockFeedback.created);
    });
  }

  // PLAY 024 v1.1 §6 — rastreia o compromisso com modal aberto. Clicar no
  // MESMO card fecha o modal (toggle); clicar noutro card troca o detalhe.
  String? _activeOccupancyId;

  void _openOccupancy(AgendaOccupancy occupancy) {
    // Toggle: se o mesmo compromisso já está aberto, fecha o modal (sem criar
    // nova tela ou novo rota).
    if (_activeOccupancyId == occupancy.id) {
      if (context.canPop()) {
        Navigator.of(context).pop();
      }
      _activeOccupancyId = null;
      return;
    }

    String? observations;
    if (occupancy.sourceBlockId != null) {
      final block = ref
          .read(agendaBlocksProvider.notifier)
          .findById(occupancy.sourceBlockId!);
      observations = block?.notes;
    }

    _activeOccupancyId = occupancy.id;
    // PLAY 024 v1.1 §3 — ações do modal dependem da ORIGEM do compromisso:
    //   • BLOCO MANUAL (persistido) → Editar/Duplicar/Excluir;
    //   • ORÇAMENTO REAL (evento oficial persistido) → somente leitura, mas com
    //     ação útil "Abrir orçamento" (não é demonstração);
    //   • MASTER/DEMO (sem origem persistida) → "Duplicar para minha agenda".
    final blockId = occupancy.sourceBlockId;
    final quoteId = occupancy.sourceQuoteId;
    final isDemo = blockId == null && quoteId == null;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AgendaProTokens.surface,
      isScrollControlled: true,
      builder: (_) => AgendaOccupancyDetailSheet(
        occupancy: occupancy,
        dayKey: _dateKey(_effectiveSelectedDay()),
        observations: observations,
        conflict:
            _isConflicting(
              occupancy,
              _itemsForDay(_effectiveSelectedDay(), _filteredOccupancies()),
            ) ||
            _commercialReferenceConflict(occupancy),
        onEdit: blockId != null
            ? () => context.push(AppRoutes.agendaEdit(blockId))
            : null,
        onDuplicate: blockId != null ? () => _duplicateBlock(blockId) : null,
        onDelete: blockId != null ? () => _deleteBlock(blockId) : null,
        // PLAY 024 v1.1 §3 (PO) — evento real vindo de ORÇAMENTO: somente
        // leitura, mas abre o orçamento oficial vinculado (origem do evento).
        onOpenQuote: quoteId != null
            ? () => context.push(AppRoutes.quotesDetail(quoteId))
            : null,
        // PLAY 024 v1.1 §3 (PO) — card demonstrativo: "Duplicar para minha
        // agenda" copia o exemplo como um BLOCO real persistido.
        onAddToMyAgenda: isDemo ? () => _addDemoToMyAgenda(occupancy) : null,
        // PLAY 024 v1.1 §3 — ver o conflito: fecha o modal e deixa visível a
        // tag CONFLITO + destaque do dia no calendário/agenda.
        onViewConflict:
            _isConflicting(
                  occupancy,
                  _itemsForDay(_effectiveSelectedDay(), _filteredOccupancies()),
                ) ||
                _commercialReferenceConflict(occupancy)
            ? () {
                if (context.canPop()) {
                  Navigator.of(context).pop();
                }
                _activeOccupancyId = null;
              }
            : null,
      ),
    ).whenComplete(() {
      if (_activeOccupancyId == occupancy.id) {
        _activeOccupancyId = null;
      }
    });
  }

  /// PLAY FINAL v1.2 §2 — DUPLICAR: abre a tela de criação (novo registro) já
  /// preenchida com os dados do compromisso de origem, para ajustar
  /// data/horário/local/observações e salvar como novo compromisso.
  Future<void> _duplicateBlock(String blockId) async {
    final block = ref.read(agendaBlocksProvider.notifier).findById(blockId);
    if (block == null || !mounted) {
      return;
    }
    // Fecha o modal de detalhes e abre a criação pré-preenchida.
    if (context.canPop()) {
      Navigator.of(context).pop();
    }
    _activeOccupancyId = null;
    final createdDate = await _pushNewBlockRoute(extra: block);
    if (createdDate == null || !mounted) {
      return;
    }
    // PLAY CORREÇÃO §5 — a cópia (novo registro real) aparece imediatamente
    // no seu dia, já pode ser editada/excluída como qualquer compromisso real.
    _ctrl().selectDay(createdDate.start);
    _ctrl().setVisibleMonth(createdDate.start);
    if (_view().viewMode != AgendaViewMode.day) {
      _ctrl().setViewMode(AgendaViewMode.day);
    }
    // A cópia também tem de estar VISÍVEL: duplicar um compromisso LIFE com a
    // tela em OPERAÇÃO gravaria no banco sem aparecer em lugar nenhum.
    if (createdDate.scope == AgendaOccupancyScope.personal &&
        _view().scope != AgendaScope.life) {
      _ctrl().setScope(AgendaScope.life);
    }
  }

  /// Abre o formulário de criação (rota já existente) e devolve o resultado
  /// tipado — ou `null` quando o usuário volta sem salvar.
  Future<AgendaBlockCreationResult?> _pushNewBlockRoute({Object? extra}) {
    return context.push<AgendaBlockCreationResult>(
      AppRoutes.agendaNew,
      extra: extra,
    );
  }

  /// PLAY 024 v1.1 §3 (PO) — "Duplicar para minha agenda": copia um card
  /// DEMONSTRATIVO (parte da MASTER) como um BLOCO real persistido, sem
  /// alterar a MASTER. Fecha o modal e avisa.
  Future<void> _addDemoToMyAgenda(AgendaOccupancy occupancy) async {
    final now = DateTime.now();
    final added = await ref
        .read(agendaBlocksProvider.notifier)
        .addBlock(
          AgendaBlock(
            id: '',
            title: occupancy.title,
            notes: 'Adicionado a partir da demonstração do OPPER PRO.',
            start: occupancy.start,
            end: occupancy.end,
            createdAt: now,
            updatedAt: now,
          ),
        );
    if (!mounted) {
      return;
    }
    if (context.canPop()) {
      Navigator.of(context).pop(); // fecha o modal de detalhe
    }
    _activeOccupancyId = null;
    if (added) {
      AgendaBlockFeedbackPresenter.showSnackBar(AgendaBlockFeedback.created);
    }
  }

  /// PLAY FINAL v1.2 §2 — EXCLUIR: solicita confirmação antes de remover.
  Future<void> _deleteBlock(String blockId) async {
    final notifier = ref.read(agendaBlocksProvider.notifier);
    final block = notifier.findById(blockId);
    if (block == null || !mounted) {
      return;
    }

    // Confirmação antes de excluir (PLAY FINAL §2).
    final confirmed = await _confirmDelete(block.title);
    if (!confirmed || !mounted) {
      return;
    }

    final deleted = await notifier.deleteBlock(blockId);
    if (!mounted) {
      return;
    }
    if (context.canPop()) {
      Navigator.of(context).pop(); // fecha o modal de detalhe
    }
    _activeOccupancyId = null;
    if (deleted) {
      AgendaBlockFeedbackPresenter.showSnackBar(AgendaBlockFeedback.deleted);
    }
  }

  Future<bool> _confirmDelete(String title) async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Excluir compromisso'),
            content: Text(
              'Tem certeza que deseja excluir "$title"?\nEsta ação não pode ser desfeita.',
            ),
            actions: [
              TextButton(
                key: const Key('agenda_delete_cancel'),
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                key: const Key('agenda_delete_confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: AgendaProTokens.statusConflict,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Excluir'),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// Estado central único (PLAY 025): Toda a Agenda (Header, Agenda, Calendário,
  /// IA, contadores e indicadores) lê a MESMA fonte — o provider
  /// [agendaproViewStateProvider] — garantindo que Agenda/Calendário/IA nunca
  /// fiquem dessincronizados e que modo (OPERAÇÃO/LIFE) e vista (Dia/Mês/Lista)
  /// atualizem todos os widgets afetados sem rebuild completo.
  AgendaProViewState _view() => ref.watch(agendaproViewStateProvider);
  AgendaproViewStateNotifier _ctrl() =>
      ref.read(agendaproViewStateProvider.notifier);

  /// DATA DE HOJE (HEADER): imutável durante a navegação (PLAY 022). Vinda do
  /// estado central; no cenário COMMERCIAL é 08/08/2026.
  DateTime _effectiveToday() => _view().today;

  /// Dia efetivo para a AGENDA (seleção persistida do calendário).
  DateTime _effectiveSelectedDay() => _view().selectedDay;

  /// Mês efetivo do calendário (controlado pelas setas do cabeçalho).
  DateTime _effectiveVisibleMonth() => _view().visibleMonth;

  /// Coleção ÚNICA filtrada pelo modo ativo (OPERAÇÃO x LIFE).
  List<AgendaOccupancy> _filteredOccupancies() =>
      _ctrl().occupanciesFor(_view().scope);

  List<AgendaOccupancy> _itemsForDay(
    DateTime day,
    List<AgendaOccupancy> occupancies,
  ) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final items = occupancies
        .where(
          (item) => item.start.isBefore(dayEnd) && item.end.isAfter(dayStart),
        )
        .toList();
    // PLAY FINAL §2 — ORDENAÇÃO DEFINITIVA: a Agenda é SEMPRE cronológica,
    // do horário mais cedo ao mais tarde. Nunca pela origem, tipo ou ordem de
    // criação. Desempate por id para estabilidade quando houver mesmo horário.
    items.sort((a, b) {
      final byStart = a.start.compareTo(b.start);
      if (byStart != 0) {
        return byStart;
      }
      return a.id.compareTo(b.id);
    });
    return items;
  }

  /// True quando [item] sobrepõe qualquer outro compromisso em [others]
  /// (considera TODOS os compromissos do dia, independente do filtro ativo).
  bool _isConflicting(AgendaOccupancy item, List<AgendaOccupancy> others) {
    for (final candidate in others) {
      if (identical(candidate, item)) continue;
      if (item.start.isBefore(candidate.end) &&
          candidate.start.isBefore(item.end)) {
        return true;
      }
    }
    return false;
  }

  /// MASTER REFERENCE FINAL v1.0 (cenário COMMERCIAL): a MASTER e o painel IA
  /// declaram exatamente __um__ conflito às 14h — a proposta do dia (Casa
  /// Petra). Os 3 eventos comerciais não se sobrepõem temporalmente, então o
  /// detector de sobreposição (não-conformante com a MASTER neste cenário
  /// congelado) não o marcaría. Para fidelidade, a proposta do cenário
  /// COMMERCIAL é sinalizada como CONFLITO na camada de APRESENTAÇÃO — sem
  /// alterar IA, providers, seed ou a regra de negócio de sobreposição.
  bool _commercialReferenceConflict(AgendaOccupancy item) {
    if (!ref.read(agendaCommercialModeProvider)) return false;
    return item.kind == AgendaOccupancyKind.proposal;
  }

  Color _colorFor(AgendaOccupancyKind kind) => kind.color;

  @override
  Widget build(BuildContext context) {
    final occupancyAsync = ref.watch(agendaOccupancyProvider);
    final demoToday = ref.watch(agendaproDemoOccupanciesProvider);

    return Scaffold(
      backgroundColor: AgendaProTokens.background,
      body: DecoratedBox(
        decoration: AgendaProTokens.chassisBody,
        child: occupancyAsync.when(
          data: (realOccupancies) {
            // PLAY 025: a coleção ÚNICA vem do estado central — filtrada pelo
            // modo ativo (OPERAÇÃO x LIFE). Em ambiente não-comercial (testes de
            // dados reais), a coleção de fallback continua real + demo.
            // COMMERCIAL (MASTER REFERENCE) mode: a Agenda mostra EXATAMENTE os
            // eventos comerciais do cenário congelado (08/08). Nunca misturada
            // com o dataset completo (que puxaria ex. "Casamento Ana & Pedro").
            final commercial = ref.watch(agendaCommercialModeProvider);
            // PLAY FINAL v1.2 §1 — o filtro OPERAÇÃO/LIFE deve valer em QUALQUER
            // modo. Antes era aplicado apenas no COMMERCIAL (que mostra a MASTER);
            // no caminho de dados reais o filtro era ignorado (mostrava tudo em
            // OPERAÇÃO e LIFE idênticos). Agora a coleção combinada é sempre
            // filtrada pelo escopo ativo.
            final combined = <AgendaOccupancy>[
              ...realOccupancies,
              ...demoToday,
            ];
            final filtered = commercial
                ? _filteredOccupancies()
                : combineScopes(combined, _view().scope);
            final selectedDay = _effectiveSelectedDay();
            final selectedItems = _itemsForDay(selectedDay, filtered);

            // PLAY 022 (estrutural): a ÚNICA navegação é a NavigationRail do
            // AppShell/GoRouter. Não existe navegação duplicada na tela.
            //
            // MASTER REFERENCE: a tela é organizada em ALTURA DE VIEWPORT —
            // cabeçalho no topo e o corpo recebendo o espaço RESTANTE. É o que
            // permite a coluna direita PREENCHER a vertical (sem o vazio) e,
            // ainda assim, rolar quando o conteúdo não couber.
            return LayoutBuilder(
              builder: (context, constraints) {
                // MASTER REFERENCE — margens MEDIDAS na referência
                // (Mockup da Agenda OPPER PRO.png, 1586×992): o conteúdo começa em x46 e
                // termina em x1552 (margem esquerda 46, direita 34), com o
                // topo em y14 e o rodapé em y971 (margem inferior 21).
                // MEDIDO na referência: conteúdo de x32 a x1557 (margem
                // esquerda 32 / direita 29), topo y14 e rodapé y970 (22).
                const padding = EdgeInsets.fromLTRB(32, 14, 29, 22);
                // MOBILE (referência 05): a composição própria cuida das
                // margens; a moldura de desktop não se aplica.
                final isMobile =
                    constraints.maxWidth < AgendaMobileDayView.breakpoint;
                final effectivePadding = isMobile ? EdgeInsets.zero : padding;
                // A composição PREENCHE a área útil — sem caixa de proporção
                // fixa. Na referência (1586×992) a coluna de contexto ocupa
                // 28,46% da largura e a folha do dia recebe o resto ATÉ A
                // MARGEM DE 29px: travar a razão 1525/956 encolhia a caixa e
                // deixava uma faixa preta à direita, que a referência não tem.
                final availWidth = math.max(
                  constraints.maxWidth - effectivePadding.horizontal,
                  0.0,
                );
                final availHeight = math.max(
                  constraints.maxHeight - effectivePadding.vertical,
                  0.0,
                );
                final contentWidth = math.min(availWidth, _maxContentWidth);
                final contentHeight = availHeight;
                return Padding(
                  padding: effectivePadding,
                  child: Center(
                    child: SizedBox(
                      width: contentWidth,
                      height: contentHeight,
                      child: Stack(
                        // A luz de ambiente nasce FORA da caixa (os arcos têm
                        // centro acima/abaixo da composição): sem isto o topo do
                        // arco A seria cortado pelo Clip padrão do Stack.
                        clipBehavior: Clip.none,
                        children: [
                          // MASTER REFERENCE — LUZ DE AMBIENTE: os dois arcos
                          // dourados de grande raio que, na referência, dão o
                          // acabamento premium ao chassi e preenchem a área
                          // abaixo do painel AGENDA DO DIA (sem eles a
                          // composição parece "três widgets sobre um vazio").
                          // No mobile a referência 05 não tem esse acabamento.
                          if (!isMobile)
                            const Positioned.fill(child: AgendaAmbientRings()),
                          _buildContent(filtered, selectedItems, combined),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
          loading: () => const Center(
            key: Key('agenda_loading_indicator'),
            child: CircularProgressIndicator(),
          ),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Não foi possível carregar a agenda.',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyLarge,
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    key: const Key('agenda_retry_button'),
                    onPressed: () => ref.invalidate(agendaBlocksProvider),
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> selectedItems,
    List<AgendaOccupancy> combined,
  ) {
    // PERFIL da empresa (mesmo dado de Configurações): as iniciais do botão
    // vêm do trade name e nunca de um nome fixo.
    final companyProfile = ref.watch(companyProfileProvider);
    // PRÓXIMOS EVENTOS — a fonte é a COLEÇÃO ATIVA da tela ([merged]):
    //   • fonte REAL (default de produção) → apenas dados PERSISTIDOS
    //     (orçamentos reais + blocos do banco). Nada é inventado: em REAL o
    //     cenário demonstrativo nem sequer é montado.
    //   • fonte MASTER (demonstração ligada de propósito no header) → o
    //     cenário congelado, coerente com o resto da tela.
    // O predicado é só apresentação: próximos compromissos, em ordem
    // cronológica, com o MESMO desempate usado na Agenda do Dia.
    final upcomingEvents = AgendaUpcomingEvents.select(
      merged,
      from: _effectiveToday(),
    );

    // PLAY 024 §10 — contadores REAIS por modo, refletindo a quantidade de
    // compromissos do dia em foco (coleção única). Usa a MESMA coleção
    // combinada (real + demo) que alimenta a lista exibida, para que OPERAÇÃO
    // e LIFE não fiquem zerados quando a fonte real está ativa.
    final allOfDay = _itemsForDay(
      _effectiveSelectedDay(),
      combineScopes(combined, AgendaScope.life),
    );
    final commercialCount = allOfDay
        .where((o) => o.scope == AgendaOccupancyScope.commercial)
        .length;
    final lifeCount = allOfDay.length;
    return LayoutBuilder(
      builder: (context, outer) {
        // MASTER: o painel do CALENDÁRIO começa em y147 — imediatamente depois
        // da faixa B do cabeçalho (que termina em y149). Em telas largas o
        // corpo encosta no cabeçalho (vão 0); na composição empilhada os 18px
        // continuam separando o cabeçalho do conteúdo.
        final wide = outer.maxWidth >= _wideBreakpoint;

        // ── MOBILE (referência oficial `05_Agenda.png`) ─────────────────────
        // Abaixo do breakpoint a tela usa a composição da prancha: cabeçalho,
        // CTA dourado, seletor Dia/Semana/Mês/Lista, navegação de datas e a
        // GRADE 08:00–22:00 com os compromissos posicionados pelo horário e
        // pela duração REAIS. Semana/Mês/Lista continuam sendo as MESMAS
        // vistas da tela larga, com a MESMA coleção e os MESMOS callbacks.
        if (outer.maxWidth < AgendaMobileDayView.breakpoint) {
          final mobileDay = _effectiveSelectedDay();
          final mobileDayItems = _itemsForDay(mobileDay, merged);
          final mobileMode = _view().viewMode;
          return AgendaMobileDayView(
            day: mobileDay,
            today: _effectiveToday(),
            items: selectedItems,
            conflictIds: <String>{
              for (final item in selectedItems)
                if (_isConflicting(item, mobileDayItems) ||
                    _commercialReferenceConflict(item))
                  item.id,
            },
            onAdd: _openNewBlock,
            onTapEvent: _openOccupancy,
            onSelectDay: _ctrl().selectDay,
            onToday: _ctrl().selectToday,
            onPreviousDay: () => _ctrl().selectDay(
              mobileDay.subtract(const Duration(days: 1)),
            ),
            onNextDay: () => _ctrl().selectDay(
              mobileDay.add(const Duration(days: 1)),
            ),
            now: ref.read(agendaBlockClockProvider)(),
            viewMode: mobileMode,
            onViewModeChanged: _ctrl().setViewMode,
            onBack: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go(AppRoutes.dashboard);
              }
            },
            onSettings: () => context.push(AppRoutes.settings),
            scopeControls: _scopeControls(
              commercialCount: commercialCount,
              lifeCount: lifeCount,
              dense: true,
            ),
            otherModeBody: switch (mobileMode) {
              AgendaViewMode.day => null,
              // Semana/Mês/Lista no celular: as vistas da tela larga foram
              // desenhadas para 1500px. A semana em sete colunas fica com
              // ~50px por dia e os títulos são cortados, então a semana tem
              // composição própria (sete faixas). Mês e Lista já são grades
              // fluidas e continuam as MESMAS da tela larga.
              AgendaViewMode.week => AgendaMobileWeekView(
                day: mobileDay,
                today: _effectiveToday(),
                occupancies: merged,
                onSelectDay: _ctrl().selectDay,
                onTapOccupancy: _openOccupancy,
                onPreviousWeek: () => _ctrl().changeWeek(-1),
                onNextWeek: () => _ctrl().changeWeek(1),
                onToday: _ctrl().selectToday,
              ),
              AgendaViewMode.month => AgendaMobileMonthView(
                month: _effectiveVisibleMonth(),
                today: _effectiveToday(),
                selectedDay: mobileDay,
                occupancies: merged,
                onSelectDay: (day) {
                  _ctrl().selectDay(day);
                  _ctrl().setViewMode(AgendaViewMode.day);
                },
                onPreviousMonth: () => _ctrl().changeMonth(-1),
                onNextMonth: () => _ctrl().changeMonth(1),
                onToday: _ctrl().selectToday,
              ),
              AgendaViewMode.list => _buildListView(merged),
            },
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // BARRA SUPERIOR da referência aprovada: marca + abas + busca +
            // ações + conta. A data por extenso NÃO vive aqui: ela pertence à
            // folha do dia (coluna direita), como no caderno aprovado.
            AgendaTopBar(
              viewMode: _view().viewMode,
              onViewModeChanged: _ctrl().setViewMode,
              onNewEvent: _openNewBlock,
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.dashboard);
                }
              },
              // PLAY 024 §1 — padrão oficial de navegação: chevron (←) discreto
              // ao lado da marca. O clique retorna às Operações (Dashboard).
              shouldShowBack: true,
              // A busca da barra superior usa o MESMO relógio da Agenda: sem
              // isso, frases relativas ("hoje", "depois das 20h") seriam
              // respondidas contra a data real da máquina.
              today: _effectiveSelectedDay(),
              clock: ref.read(agendaBlockClockProvider),
              operatorInitials: operatorInitialsFromTradeName(
                companyProfile?.tradeName,
              ),
              onProfile: () => context.push(AppRoutes.settingsCompany),
            ),
            // MEDIDO na referência: a folha do dia nasce em y119, ou seja,
            // 29px abaixo da faixa de comando (que termina em y90).
            SizedBox(height: wide ? 29 : 16),
            // O CORPO consome exatamente o espaço que sobrou do cabeçalho — é o
            // que faz as DUAS colunas preencherem a vertical da página.
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  final viewMode = _view().viewMode;
                  // O ESTADO VAZIO vive DENTRO da área rolável (abaixo da
                  // coluna esquerda): assim ele nunca disputa altura com o
                  // corpo e a tela se mantém sem estouro em qualquer janela.
                  final emptyState = merged.isEmpty
                      ? <Widget>[
                          const SizedBox(height: 20),
                          AgendaEmptyState(onNewBlock: _openNewBlock),
                        ]
                      : const <Widget>[];
                  if (viewMode == AgendaViewMode.month ||
                      viewMode == AgendaViewMode.list ||
                      viewMode == AgendaViewMode.week) {
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        // A vista ocupa a ALTURA DO CORPO mesmo com poucos
                        // registros: o painel (semana/mês/lista) é a superfície
                        // principal, nunca uma faixa solta no topo da página.
                        constraints: BoxConstraints(minHeight: h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            switch (viewMode) {
                              AgendaViewMode.month => _buildMonthView(
                                merged,
                                height: h,
                                scopeControls: _scopeControls(
                                  commercialCount: commercialCount,
                                  lifeCount: lifeCount,
                                ),
                              ),
                              AgendaViewMode.week => _buildWeekView(
                                merged,
                                height: h,
                                scopeControls: _scopeControls(
                                  commercialCount: commercialCount,
                                  lifeCount: lifeCount,
                                ),
                              ),
                              _ => _buildListView(
                                merged,
                                height: h,
                                scopeControls: _scopeControls(
                                  commercialCount: commercialCount,
                                  lifeCount: lifeCount,
                                ),
                              ),
                            },
                            ...emptyState,
                          ],
                        ),
                      ),
                    );
                  }

                  if (!wide) {
                    // Composição empilhada (telas estreitas): FOLHA DO DIA →
                    // CALENDÁRIO → CLIMA → PRÓXIMOS EVENTOS, rolando como uma
                    // página. Nada é reduzido nem removido.
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildNotebookDay(
                            merged,
                            selectedItems,
                            scopeControls: _scopeControls(
                              commercialCount: commercialCount,
                              lifeCount: lifeCount,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildCalendarPanel(merged),
                          const SizedBox(height: 16),
                          AgendaWeatherCard(
                            clock: ref.read(agendaBlockClockProvider),
                          ),
                          const SizedBox(height: 16),
                          AgendaUpcomingEventsCard(
                            events: upcomingEvents,
                            onTapEvent: _openOccupancy,
                            onViewAll: () =>
                                _ctrl().setViewMode(AgendaViewMode.list),
                          ),
                          ...emptyState,
                        ],
                      ),
                    );
                  }

                  // DUAS COLUNAS — composição da REFERÊNCIA APROVADA
                  // ("Agenda Inteligente em Preto e Dourado"):
                  //
                  //   ESQUERDA (coluna estreita)  CALENDÁRIO mensal → CLIMA →
                  //                               PRÓXIMOS EVENTOS
                  //   DIREITA  (coluna larga)      FOLHA DO DIA — caderno
                  //                                preto com argolas douradas
                  //
                  // A folha do dia é a protagonista: recebe a maior largura e
                  // toda a altura, e é ela que converte horário em posição
                  // vertical. A coluna esquerda é o contexto (quando, que tempo
                  // faz, o que vem depois).
                  final (leftWidth, gap) = _notebookSplitFor(w);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: leftWidth,
                        // MEDIDO: a coluna de contexto nasce 18px abaixo da
                        // folha (y137 contra y119 na referência).
                        child: _buildReferenceLeftColumn(
                          merged,
                          upcomingEvents,
                          availableHeight: h,
                          availableWidth: leftWidth,
                        ),
                      ),
                      SizedBox(width: gap),
                      Expanded(
                        // PROPORÇÃO DA FOLHA (referência 1586×992): a página
                        // nasce no TOPO do corpo (y119, 18px acima do painel
                        // do calendário) e termina na MESMA linha de base da
                        // coluna de contexto (y970) — as duas colunas fecham
                        // juntas, sem faixa morta no rodapé.
                        child: _buildNotebookDay(
                          merged,
                          selectedItems,
                          scopeControls: _scopeControls(
                            commercialCount: commercialCount,
                            lifeCount: lifeCount,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // =========================================================================
  // COMPOSIÇÃO DA REFERÊNCIA APROVADA — "Agenda Inteligente em Preto e Dourado"
  // =========================================================================

  /// Breakpoint da composição em duas colunas (calendário à esquerda, folha do
  /// dia à direita). Abaixo disto a tela empilha e rola como página.
  static const double _wideBreakpoint = 980.0;

  /// Divisão horizontal da referência: a coluna do calendário ocupa ~30% da
  /// largura útil e o vão é proporcional (~5%, limitado para não abrir um
  /// deserto em janelas muito largas). A folha do dia fica com todo o resto —
  /// é ela a protagonista da composição.
  static (double, double) _notebookSplitFor(double width) {
    // MEDIDO na referência (1584 de largura útil): coluna do calendário em
    // 451px (28,5%) e vão de 30px (1,9%) até a lombada da folha. O teto de
    // 470px evita que o calendário vire uma faixa larga em monitores grandes.
    // MEDIDO (1586, 26/10/2026 — master vigente): coluna esquerda 32→466
    // (434px de 1525 = 28,5%) e vão de 16px até a BORDA EXTERNA da folha
    // (466→482). A folha começa em x482 e termina em x1557 (1075px). O vão
    // anterior (44px) era medido até a BORDA DO PAPEL dentro da lombada, e
    // por isso a folha nascia 28px estreita em relação ao mockup.
    final left = (width * 0.2846).clamp(300.0, 470.0).toDouble();
    final gap = (width * 0.0105).clamp(10.0, 20.0).toDouble();
    return (left, gap);
  }

  /// COLUNA ESQUERDA da referência: CALENDÁRIO mensal, CLIMA e PRÓXIMOS
  /// EVENTOS, nessa ordem. A coluna é de CONTEXTO — quem, quando, que tempo
  /// faz e o que vem depois —, por isso é estreita e tranquila.
  Widget _buildReferenceLeftColumn(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> upcomingEvents, {
    required double availableHeight,
    required double availableWidth,
  }) {
    final metrics = _calendarMetrics(math.max(availableWidth - 18, 0));
    final rows = _calendarWeekRows();

    // ── ORÇAMENTO VERTICAL DA COLUNA (MEDIDO NA REFERÊNCIA) ──────────────
    // Na referência as seções empilham de y137 a y970 (833px):
    //   CALENDÁRIO      137→457 (320px, 38,4%)
    //   CLIMA           466→754 (288px, 34,6%)
    //   PRÓXIMOS EVENTOS 763→970 (207px, o que sobra)
    // Os vãos entre cartões são de 9px. O orçamento é recalculado para a
    // altura real da janela mantendo as MESMAS proporções — é o que faz a
    // coluna fechar na linha de base da folha do dia.
    //
    // Altura do painel = moldura externa (recuo 8 + borda 1 = 18) + interior
    // do calendário (`metrics.chrome` = recuos + visor + linha dos dias) +
    // linhas do grid. A conta é FECHADA: é ela que impede o RenderFlex de
    // estourar 8px no rodapé do painel.
    const panelChrome = 18.0;
    // A coluna começa 18px abaixo do topo do corpo (o calendário alinha com o
    // cabeçalho da folha do dia) — esse recuo faz parte do orçamento.
    const topInset = 18.0;
    final columnHeight = math.max(availableHeight - topInset, 0.0);
    final calendarBudget = (columnHeight * 0.384).clamp(250.0, 420.0);
    final cell = ((calendarBudget - metrics.chrome - panelChrome - (rows - 1) * 6) /
            rows)
        .clamp(26.0, 56.0);
    final calendarHeight =
        metrics.chrome + panelChrome + rows * cell + (rows - 1) * 6;

    const gapCalendarWeather = 8.0;
    const gapWeatherUpcoming = 8.0;

    // CLIMA — faixa MEDIDA na referência: 288px de 833px de coluna (34,6%),
    // recalibrada para a altura real da janela. O cartão dentro dela mantém a
    // anatomia do mockup (selo, temperatura, 8 horas, indicadores) e é ele que
    // devolve à composição a proporção original do bloco.
    var weatherHeight = AgendaWeatherCard.bandHeight(columnHeight);

    // LEGENDA — removida da composição visual (a referência não a tem). O
    // widget e a chave semântica continuam no código, desligados: nenhum
    // estado, cor ou regra de evento foi alterado.
    const showLegend = false;
    final gapUpcomingLegend = showLegend ? 6.0 : 0.0;
    final legendHeight = showLegend ? 22.0 : 0.0;

    double chromeOf(double weatherBand) =>
        calendarHeight +
        gapCalendarWeather +
        weatherBand +
        gapWeatherUpcoming +
        gapUpcomingLegend +
        legendHeight;

    // Piso de PRÓXIMOS EVENTOS: UM card (abaixo disso a coluna rola inteira).
    final minUpcoming =
        AgendaUpcomingEventsCard.rowHeight +
        AgendaUpcomingEventsCard.chromeHeight;

    // PISO DE COMPOSIÇÃO — os TRÊS cards da referência.
    // Somadas as proporções medidas (38,4% + 34,6%) e os dois vãos, algumas
    // janelas ficam 1–3px abaixo do que o painel precisa para fechar os três
    // cards INTEIROS. Em vez de degradar para dois cards (o que a referência
    // não mostra), a diferença é absorvida pela faixa do CLIMA — que é
    // proporcional e cede poucos pixels sem mudar de anatomia nem a ordem da
    // composição. Acima de [maxSnapPx] a sobra é real: a coluna rola inteira.
    const maxSnapPx = 8.0;
    // +1px de folga, a mesma convenção de [AgendaUpcomingEventsCard.heightFor]:
    // um encaixe exato deixa o último card na fronteira do recorte quando o
    // arredondamento do layout cai para baixo.
    final masterUpcoming = AgendaUpcomingEventsCard.threeCardsHeight + 1.0;
    var upcomingBudget = math.max(
      columnHeight - chromeOf(weatherHeight),
      minUpcoming,
    );
    final shortfall = masterUpcoming - upcomingBudget;
    if (shortfall > 0 && shortfall <= maxSnapPx) {
      weatherHeight -= shortfall;
      upcomingBudget = masterUpcoming;
    }

    final chrome = chromeOf(weatherHeight);

    // Janela baixa: a coluna rola inteira. Nada é cortado nem espremido.
    // O piso é UM card: abaixo disso não há composição possível na coluna e a
    // página inteira rola. Entre um card e o bloco de três (janelas menores que
    // a referência, ex. 1440×900) o painel mostra quantos cards INTEIROS cabem
    // — prefere-se 1–2 cards sem corte e sem faixa morta a três cards com
    // 56px de vazio no rodapé. O limite está documentado no relatório.
    if (chrome + minUpcoming > columnHeight) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCalendarPanel(merged, cellHeight: cell),
            const SizedBox(height: gapCalendarWeather),
            AgendaWeatherCard(clock: ref.read(agendaBlockClockProvider)),
            const SizedBox(height: gapWeatherUpcoming),
            AgendaUpcomingEventsCard(
              events: upcomingEvents,
              onTapEvent: _openOccupancy,
              onViewAll: () => _ctrl().setViewMode(AgendaViewMode.list),
              limited: true,
            ),
            if (showLegend) ...[
              SizedBox(height: gapUpcomingLegend),
              SizedBox(height: legendHeight, child: _buildLegend()),
            ],
          ],
        ),
      );
    }

    // A sobra vertical fica com PRÓXIMOS EVENTOS: é a lista que cresce com a
    // janela, enquanto calendário e clima mantêm tamanho fixo.

    return Padding(
      padding: const EdgeInsets.only(top: topInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: calendarHeight,
            child: _buildCalendarPanel(merged, cellHeight: cell),
          ),
          const SizedBox(height: gapCalendarWeather),
          SizedBox(
            height: weatherHeight,
            child: AgendaWeatherCard(
              clock: ref.read(agendaBlockClockProvider),
              height: weatherHeight,
            ),
          ),
          const SizedBox(height: gapWeatherUpcoming),
          SizedBox(
            height: upcomingBudget,
            child: AgendaUpcomingEventsCard(
              events: upcomingEvents,
              onTapEvent: _openOccupancy,
              onViewAll: () => _ctrl().setViewMode(AgendaViewMode.list),
              limited: true,
              height: upcomingBudget,
            ),
          ),
          if (showLegend) ...[
            SizedBox(height: gapUpcomingLegend),
            SizedBox(height: legendHeight, child: _buildLegend()),
          ],
        ],
      ),
    );
  }

  /// Seletor de OPERAÇÃO/LIFE + REAL/MASTER. Na referência ele não existe na
  /// faixa de comando; por isso é entregue ao cabeçalho da vista ativa, onde a
  /// composição deixa espaço livre.
  Widget _scopeControls({
    int? commercialCount,
    int? lifeCount,
    bool dense = false,
  }) {
    return AgendaScopeControls(
      dense: dense,
      powerModeOn: _view().scope == AgendaScope.life,
      powerReadOnly: false,
      onPowerModeChanged: (life) =>
          _ctrl().setScope(life ? AgendaScope.life : AgendaScope.commercial),
      commercialCount: commercialCount,
      lifeCount: lifeCount,
      commercialSource: ref.watch(agendaCommercialModeProvider),
      onSourceChanged: (commercial) =>
          ref.read(agendaCommercialModeProvider.notifier).setCommercial(commercial),
    );
  }

  /// COLUNA DIREITA — a FOLHA DO DIA em formato de caderno preto com argolas
  /// douradas. Recebe os MESMOS compromissos reais e o MESMO relógio da tela.
  Widget _buildNotebookDay(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> selectedItems, {
    Widget? scopeControls,
  }) {
    final selectedDay = _effectiveSelectedDay();
    final allDayItems = _itemsForDay(selectedDay, merged);
    final conflictIds = <String>{
      for (final item in selectedItems)
        if (_isConflicting(item, allDayItems) ||
            _commercialReferenceConflict(item))
          item.id,
    };

    return AgendaNotebookDayPanel(
      day: selectedDay,
      items: selectedItems,
      conflictIds: conflictIds,
      onTapEvent: _openOccupancy,
      onPreviousDay: () =>
          _ctrl().selectDay(selectedDay.subtract(const Duration(days: 1))),
      onNextDay: () =>
          _ctrl().selectDay(selectedDay.add(const Duration(days: 1))),
      onToday: () => _ctrl().selectToday(),
      now: ref.read(agendaBlockClockProvider)(),
      eventCountLabel: selectedItems.isEmpty
          ? 'Nenhum evento'
          : _eventCountLabel(selectedItems.length),
      scopeControls: scopeControls,
      emptyAction: OutlinedButton.icon(
        onPressed: _openNewBlock,
        icon: const Icon(Icons.add),
        label: const Text('Adicionar compromisso'),
      ),
    );
  }

  /// ABA SEMANA — sete dias do período visível, lado a lado, com os MESMOS
  /// cards da Agenda do Dia. Cada coluna é a semana de Domingo a Sábado, a
  /// mesma ordem oficial do calendário.
  Widget _buildWeekView(
    List<AgendaOccupancy> occupancies, {
    double? height,
    Widget? scopeControls,
  }) {
    return AgendaWeekView(
      day: _effectiveSelectedDay(),
      occupancies: occupancies,
      height: height,
      scopeControls: scopeControls,
      onSelectDay: _ctrl().selectDay,
      onTapOccupancy: _openOccupancy,
      onPreviousWeek: () => _ctrl().changeWeek(-1),
      onNextWeek: () => _ctrl().changeWeek(1),
      onToday: _ctrl().selectToday,
      onOpenDay: (day) {
        _ctrl().selectDay(day);
        _ctrl().setViewMode(AgendaViewMode.day);
      },
    );
  }

  /// Métricas do painel do CALENDÁRIO derivadas da LARGURA da trilha do grid.
  ///
  /// A MESMA conta alimenta o orçamento vertical da coluna (em
  /// [_buildRightModule]) e a construção do painel (aqui): é isso que faz o
  /// calendário crescer junto com a coluna, em vez de ficar um mini-widget.
  ///
  ///   monthFont/monthBox — display do mês (referência: 19px numa coluna de
  ///     544px; aqui o visor acompanha a coluna);
  ///   columnWidth — largura de cada célula;
  ///   weekdayFont — linha Dom→Sáb;
  ///   chrome — tudo o que o painel do CALENDÁRIO gasta FORA do grid (recuos +
  ///     visor + vão + linha dos dias da semana + vão). NÃO inclui a moldura do
  ///     painel usinado que o contém (somada por quem faz o orçamento).
  static ({
    double monthFont,
    double monthBox,
    double weekdayFont,
    double spacing,
    double columnWidth,
    double chrome,
  })
  _calendarMetrics(double track) {
    final spacing = track < 300 ? 4.0 : 7.0;
    final columnWidth = math.max((track - spacing * 6) / 7, 0.0);
    // Visor do mês: 13px em caixa alta (MASTER); o visor tem 30px de altura.
    final monthFont = ((track + 20) / 34).clamp(12.0, 14.0);
    const monthBox = 30.0;
    final weekdayFont = (columnWidth / 5.6).clamp(12.0, 15.0);
    // Recuos (10 topo + 4 base) + visor + vão 15 + linha Dom→Sáb (22) + vão 4.
    final chrome = 55.0 + monthBox;
    return (
      monthFont: monthFont,
      monthBox: monthBox,
      weekdayFont: weekdayFont,
      spacing: spacing,
      columnWidth: columnWidth,
      chrome: chrome,
    );
  }

  /// Quantidade de semanas (linhas) do mês VISÍVEL no calendário da coluna
  /// esquerda. Meses que começam no sábado pedem 6 linhas; a maioria pede 5.
  int _calendarWeekRows() {
    final month = _effectiveVisibleMonth();
    final gridStart = AgendaCalendarBuilder.gridStartFor(month);
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final lead = gridStart.difference(firstOfMonth).inDays.abs();
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    return ((lead + daysInMonth) / 7).ceil();
  }

  Widget _buildCalendar(
    List<AgendaOccupancy> occupancies, {
    double? cellHeight,
  }) {
    // §1 — ordem OFICIAL Dom→Sáb, vinda da fonte única da feature.
    final month = _effectiveVisibleMonth();
    final gridStart = AgendaCalendarBuilder.gridStartFor(month);
    const weekDays = AgendaCalendarBuilder.weekDayLabels;

    return Container(
      key: const Key('agenda_calendar'),
      // Recuos MEDIDOS na MASTER: o capô interno é apertado (o calendário
      // precisa do espaço para as CÉLULAS, não para as molduras). O recuo
      // inferior é menor (4px) porque a referência fecha o painel a 13px do
      // fim da última linha do grid.
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
      decoration: BoxDecoration(
        // Capô interno do painel único (P4): superfície de display recuada
        // dentro da fascia, SEM moldura dupla e SEM profundidade própria —
        // a profundidade pertence ao painel usinado que a contém.
        color: const Color(0xFF0A0A0A),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final metrics = _calendarMetrics(constraints.maxWidth);
          // CÉLULA: a largura vem da trilha do grid; a ALTURA vem do orçamento
          // vertical da coluna ([cellHeight]) — assim o calendário ocupa a
          // coluna direita inteira, com células GRANDES e legíveis. Sem
          // orçamento (composição empilhada) a célula é quase quadrada.
          final cellExtent =
              cellHeight ?? metrics.columnWidth.clamp(38.0, 112.0);
          return Column(
            // Quando a célula é limitada pelo teto (janela muito alta), o
            // conjunto permanece CENTRADO no painel: o respiro vira margem do
            // visor, nunca um vazio no rodapé.
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _monthDisplay(month, metrics),
              // MASTER: do fim do visor do mês à linha Dom→Sáb são 15px.
              const SizedBox(height: 15),
              SizedBox(
                height: 22,
                child: Row(
                  children: weekDays
                      .map(
                        (label) => Expanded(
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: AgendaProTokens.typoStatusBar.copyWith(
                              // MASTER: a linha Dom→Sáb é DOURADA (rótulo de
                              // painel), não cinza — é ela que separa o visor
                              // do grid na referência.
                              color: AgendaProTokens.primaryAction,
                              fontWeight: FontWeight.w600,
                              fontSize: metrics.weekdayFont,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ),
              // MASTER: da linha Dom→Sáb ao topo do grid são 4px.
              const SizedBox(height: 4),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 7 * _calendarWeekRows(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: metrics.spacing,
                  // MASTER: célula de ~44px com passo vertical de ~50px — o
                  // vão entre linhas é de 6px (passo − célula).
                  mainAxisSpacing: 6.0,
                  mainAxisExtent: cellExtent,
                ),
                itemBuilder: (context, index) {
                  final day = gridStart.add(Duration(days: index));
                  return _buildDayCell(day, month, occupancies, cellExtent);
                },
              ),
            ],
          );
        },
      ),
    );
  }

  /// Visor do mês com a NAVEGAÇÃO INTEGRADA ao painel do calendário: os mesmos
  /// encoders do cabeçalho (chevrons dourados em chassis), agora no próprio
  /// display — o calendário governa o próprio mês, como um calendário de
  /// verdade, em vez de depender de controles distantes.
  Widget _monthDisplay(
    DateTime month,
    ({
      double monthFont,
      double monthBox,
      double weekdayFont,
      double spacing,
      double columnWidth,
      double chrome,
    })
    metrics,
  ) {
    return SizedBox(
      height: metrics.monthBox,
      child: Container(
        decoration: AgendaProTokens.glassInsert(
          radius: AgendaProTokens.radiusMachine,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                // MASTER: o visor do mês é CAIXA ALTA DOURADA, com
                // espacejamento de rótulo ("DE SETEMBRO 2026"), alinhado à
                // esquerda — os chevrons ficam agrupados à direita.
                'DE ${_monthLabel(month)}'.toUpperCase(),
                textAlign: TextAlign.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AgendaProTokens.typoOverline.copyWith(
                  color: AgendaProTokens.primaryAction,
                  fontSize: metrics.monthFont,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.6,
                  height: 1.35,
                ),
              ),
            ),
            _calendarNavButton(
              key: const Key('agenda_calendar_previous_month'),
              icon: Icons.chevron_left,
              tooltip: 'Mês anterior',
              onPressed: () => _ctrl().changeMonth(-1),
            ),
            _calendarNavButton(
              key: const Key('agenda_calendar_next_month'),
              icon: Icons.chevron_right,
              tooltip: 'Próximo mês',
              onPressed: () => _ctrl().changeMonth(1),
            ),
          ],
        ),
      ),
    );
  }

  /// Encoder de navegação de mês do painel do calendário (mesma linguagem das
  /// teclas do cabeçalho: chassis + filete, sem elevação de app).
  Widget _calendarNavButton({
    required Key key,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: key,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 32,
            height: 32,
            child: Icon(icon, size: 20, color: AgendaProTokens.primaryAction),
          ),
        ),
      ),
    );
  }

  /// PLAY 024 §11 — true quando o dia contém pelo menos um conflito de
  /// horário (sobreposição entre dois ou mais compromissos).
  bool _dayHasConflict(DateTime day, Iterable<AgendaOccupancy> items) {
    final list = items.toList(growable: false);
    for (var i = 0; i < list.length; i++) {
      if (list.any(
        (other) =>
            !identical(other, list[i]) &&
            list[i].start.isBefore(other.end) &&
            other.start.isBefore(list[i].end),
      )) {
        return true;
      }
    }
    return false;
  }

  Widget _buildDayCell(
    DateTime day,
    DateTime month,
    List<AgendaOccupancy> occupancies,
    double cellExtent,
  ) {
    final items = _itemsForDay(day, occupancies);
    final dayConflict = _dayHasConflict(day, items);
    final selected = _sameDay(day, _effectiveSelectedDay());
    // Relógio injetável: o anel de "hoje" acompanha o MESMO "hoje" do header
    // (antes usava DateTime.now() direto, divergindo do estado central).
    final today = _sameDay(day, _effectiveToday());
    final inMonth = day.month == month.month && day.year == month.year;
    // ESCALA DA CÉLULA: o disco do dia, o número e o respiro dos pilotos
    // acompanham o tamanho da célula — é o que mantém o calendário GRANDE
    // legível (número de 11,5px numa célula de 44px da referência; até ~18px
    // numa célula de 90px) em vez de um grid de células grandes com tinta
    // minúscula.
    final discSize = (cellExtent * 0.44).clamp(21.0, 34.0);
    final numberSize = (discSize * 0.62).clamp(12.0, 18.5);
    final pilotsGap = cellExtent >= 70 ? 7.0 : 5.0;
    final narrow = cellExtent < 46;

    // Anel fino: Hoje = ouro; Selecionado = cyan (só interação/foco). Ambos
    // exclusivos — cyan vence quando o dia selecionado também é hoje.
    // §7 — SELECIONADO = contorno DOURADO discreto (padrão OPPER PRO), evitando
    // círculos gigantes/efeitos exagerados. HOJE, quando não selecionado,
    // mantém um anel dourado mais fino para não competir com a seleção.
    final BorderSide? ringSide;
    if (selected) {
      ringSide = const BorderSide(
        color: AgendaProTokens.primaryAction,
        width: AgendaProTokens.borderFocus,
      );
    } else if (today) {
      ringSide = BorderSide(
        color: AgendaProTokens.primaryAction.withValues(alpha: 0.55),
        width: 1.2,
      );
    } else {
      ringSide = null;
    }

    // Cor do número do dia: ouro quando é hoje; branco forte quando
    // selecionado; secundária caso contrário.
    final numberColor = !inMonth
        ? AgendaProTokens.textMuted.withValues(alpha: 0.5)
        : today
        ? AgendaProTokens.primaryAction
        : selected
        ? AgendaProTokens.textPrimary
        : AgendaProTokens.textSecondary;

    return Material(
      // MOCKUP: o grid do mês é uma SUPERFÍCIE PLANA — as células não são
      // módulos usinados. Só o dia selecionado/hoje ganha contorno dourado.
      color: Colors.transparent,
      // Sem elevação de Material; profundidade vem do acabamento de módulo.
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
        side: ringSide ?? BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('agenda_day_${_dateKey(day)}'),
        onTap: () => _ctrl().selectDay(day),
        // PLAY 024 §9 — hover: glow suave (solo interação, nunca contínuo).
        hoverColor: AgendaProTokens.interaction.withValues(alpha: 0.08),
        highlightColor: Colors.transparent,
        splashColor: AgendaProTokens.interaction.withValues(alpha: 0.04),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
          child: DecoratedBox(
            decoration: BoxDecoration(
              // MOCKUP: sem corpo de metal por célula. Um dia de outro mês
              // continua visivelmente mais apagado (pela cor do número) e o
              // dia em foco recebe apenas o realce da seleção.
              gradient: null,
              color: inMonth && selected
                  ? AgendaProTokens.primaryAction.withValues(alpha: 0.06)
                  : null,
              // Borda uniforme (uniform colors p/ borderRadius válido).
              border: inMonth && (today || selected)
                  ? Border.all(
                      color: today
                          ? AgendaProTokens.primaryAction.withValues(
                              alpha: 0.55,
                            )
                          : AgendaProTokens.primaryAction,
                    )
                  : null,
              boxShadow: null,
            ),
            child: Stack(
              children: [
                // Bisel/recesso ficam restritos ao dia em foco: o grid limpo é
                // a leitura do mockup.
                if (inMonth && (today || selected))
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 1,
                      color: selected
                          ? AgendaProTokens.interaction.withValues(alpha: 0.4)
                          : AgendaProTokens.chassisTopEdge,
                    ),
                  ),
                // Recesso inferior (base mais escura que aprofunda o módulo).
                if (inMonth && (today || selected))
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 1,
                      color: today
                          ? AgendaProTokens.primaryAction.withValues(alpha: 0.5)
                          : AgendaProTokens.chassisBottomEdge,
                    ),
                  ),
                // PLAY 024 §11 — conflito: pequeno marcador dourado discreto no
                // canto superior direito, facilitando localizar o dia sem
                // dominar a célula (sem vermelho, sem animação).
                if (dayConflict)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AgendaProTokens.primaryAction.withValues(
                          alpha: 0.85,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: AgendaProTokens.ledEmissionSubtle(
                          AgendaProTokens.primaryAction,
                        ),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: narrow ? 4 : 6),
                  // A célula é dimensionada pela ALTURA da coluna (MASTER):
                  // em janelas baixas ela pode ficar 1px abaixo do necessário
                  // para o número + os pilotos. O [FittedBox] apenas REDUZ o
                  // conjunto quando isso acontece (nas medidas da MASTER nada
                  // muda) — o conteúdo nunca é cortado nem estoura o grid.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Dia como piloto quando hoje (ouro); cyan-tint quando
                        // selecionado. Disco com emissão de piloto.
                        AnimatedContainer(
                          duration: AgendaProTokens.microInteractionDuration,
                          curve: AgendaProTokens.microInteractionCurve,
                          width: discSize,
                          height: discSize,
                          alignment: Alignment.center,
                          decoration: today
                              ? BoxDecoration(
                                  // MOCKUP: o dia de hoje é um QUADRADO
                                  // dourado de cantos suaves (não um círculo).
                                  color: AgendaProTokens.primaryAction,
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: AgendaProTokens.ledEmission(
                                    AgendaProTokens.primaryAction,
                                  ),
                                )
                              : null,
                          child: Text(
                            '${day.day}',
                            style: AgendaProTokens.typoBody.copyWith(
                              color: today
                                  ? AgendaProTokens.background
                                  : numberColor,
                              fontWeight: FontWeight.w700,
                              fontSize: numberSize,
                              height: 1,
                            ),
                          ),
                        ),
                        // Pilotos semânticos sob a data (LEDs miniatura com
                        // emissão).
                        if (items.isNotEmpty) ...[
                          SizedBox(height: pilotsGap),
                          SizedBox(
                            height: 5,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (
                                  var i = 0;
                                  i < items.length && i < 3;
                                  i++
                                ) ...[
                                  Container(
                                    width: 4,
                                    height: 4,
                                    margin: EdgeInsets.only(
                                      left: i == 0 ? 0 : 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _colorFor(items[i].kind),
                                      shape: BoxShape.circle,
                                      boxShadow: AgendaProTokens.ledEmission(
                                        _colorFor(items[i].kind),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Contagem do painel na forma da MASTER ("2 eventos", nunca "2 evento(s)").
  static String _eventCountLabel(int count) =>
      count == 1 ? '1 evento' : '$count eventos';

  Widget _buildLegend() {
    Widget item(String label, Color color, {IconData? icon}) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Marcadores de legenda: pilot lights circulares (facelift de
          // hardware via cor semântica; mantém o ícone para testes).
          Icon(icon ?? Icons.circle, size: 11, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(
              fontSize: 10,
              letterSpacing: 0.1,
            ),
          ),
        ],
      );
    }

    return Wrap(
      key: const Key('agenda_legend'),
      // Coluna estreita da referência: a legenda é compacta e cabe em até duas
      // linhas curtas (nunca é cortada pelo orçamento vertical da coluna).
      spacing: 14,
      runSpacing: 4,
      children: [
        item('Confirmado', AgendaOccupancyKind.confirmed.color),
        item('Proposta pendente', AgendaOccupancyKind.proposal.color),
        item('Evento', AgendaOccupancyKind.event.color),
        item('Bloqueio', AgendaOccupancyKind.block.color),
        item(
          'Conflito de horários',
          AppColors.error,
          icon: Icons.warning_amber_rounded,
        ),
      ],
    );
  }

  /// Painel do calendário compacto (chassis) — ocupa o TOPO da coluna direita,
  /// acima da Agenda Pro Intelligence (MASTER REFERENCE FINAL v1.0).
  Widget _buildCalendarPanel(
    List<AgendaOccupancy> occupancies, {
    double? cellHeight,
  }) {
    return Container(
      key: const Key('agenda_smart_module'),
      decoration: BoxDecoration(
        // Corpo usinado da fascia (mesmo material da Agenda e da IA).
        gradient: AgendaProTokens.brushedMetalSheen,
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusChassis),
        border: Border.all(color: AgendaProTokens.border),
        boxShadow: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      padding: const EdgeInsets.all(8),
      clipBehavior: Clip.antiAlias,
      child: _buildCalendar(occupancies, cellHeight: cellHeight),
    );
  }

  /// PLAY 025 — VISTA MENSAL (modo "Mês"): calendário mensal ampliado como
  /// protagonista. Consome a MESMA coleção filtrada ([occupancies]) e a MESMA
  /// seleção ([selectedDay]); clicar num dia atualiza o estado central.
  Widget _buildMonthView(
    List<AgendaOccupancy> occupancies, {
    double? height,
    Widget? scopeControls,
  }) {
    return AgendaMonthView(
      month: _effectiveVisibleMonth(),
      occupancies: occupancies,
      selectedDay: _effectiveSelectedDay(),
      height: height,
      scopeControls: scopeControls,
      onPreviousMonth: () => _ctrl().changeMonth(-1),
      onNextMonth: () => _ctrl().changeMonth(1),
      onToday: _ctrl().selectToday,
      onSelectDay: (day) {
        _ctrl().selectDay(day);
        _ctrl().setViewMode(AgendaViewMode.day);
      },
    );
  }

  /// PLAY 025 — VISTA EM LISTA (modo "Lista"): visão cronológica dos
  /// compromissos do mês visível, com o card oficial. Mesma coleção única.
  Widget _buildListView(
    List<AgendaOccupancy> occupancies, {
    Widget? scopeControls,
    double? height,
  }) {
    return AgendaListView(
      month: _effectiveVisibleMonth(),
      occupancies: occupancies,
      scopeControls: scopeControls,
      height: height,
      onTapOccupancy: _openOccupancy,
      onPreviousMonth: () => _ctrl().changeMonth(-1),
      onNextMonth: () => _ctrl().changeMonth(1),
      onToday: _ctrl().selectToday,
    );
  }

  String _monthLabel(DateTime date) {
    const months = [
      'Janeiro',
      'Fevereiro',
      'Março',
      'Abril',
      'Maio',
      'Junho',
      'Julho',
      'Agosto',
      'Setembro',
      'Outubro',
      'Novembro',
      'Dezembro',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  bool _sameDay(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  String _dateKey(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }
}

/// PLAY FINAL v1.2 §1 — aplica o filtro OPERAÇÃO/LIFE a uma coleção combinada
/// (reais + demo) no caminho de dados reais, espelhando a semântica central:
/// OPERAÇÃO → somente comerciais; LIFE → toda a agenda (comerciais + pessoais).
List<AgendaOccupancy> combineScopes(
  List<AgendaOccupancy> occupancies,
  AgendaScope scope,
) {
  if (scope == AgendaScope.life) {
    return occupancies;
  }
  return occupancies
      .where((o) => o.scope == AgendaOccupancyScope.commercial)
      .toList(growable: false);
}
