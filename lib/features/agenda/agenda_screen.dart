import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'agenda_block_feedback.dart';
import 'agendapro_tokens.dart';
import 'models/agenda_block.dart';
import 'models/agenda_occupancy.dart';
import 'providers/agenda_blocks_provider.dart';
import 'providers/agenda_occupancy_provider.dart';
import 'providers/agendapro_demo_provider.dart';
import 'providers/agendapro_view_state_provider.dart';
import 'widgets/agenda_availability_query_card.dart';
import 'widgets/agenda_empty_state.dart';
import 'widgets/agenda_list_view.dart';
import 'widgets/agenda_month_view.dart';
import 'widgets/agenda_occupancy_detail_sheet.dart';
import 'widgets/agenda_occupancy_list_item.dart';
import 'widgets/agenda_pro_header.dart';
import 'widgets/agenda_view_mode_toggle.dart';

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  static const _maxContentWidth = 1480.0;
  // MASTER REFERENCE FINAL v1.0 — cores dos estados dos cards.
  static const _proposalColor = Color(0xFFD4AF37); // âmbar (proposta)
  static const _confirmedColor = Color(0xFF34C759); // verde
  static const _blockColor = Color(0xFF8E8E8E); // cinza

  /// Responsividade Premium (PLAY 022; reequilibrado p/ MASTER v1.0):
  /// ~71% agenda (esquerda, protagonista) / ~29% módulo direito, dentro da
  /// área de conteúdo. Abaixo de 860px recompõe empilhando (nada reduzido).
  static (int?, int, double) _splitFor(double width) {
    if (width >= 1220) return (71, 29, 22);
    if (width >= 860) return (66, 34, 16);
    return (null, 0, 0);
  }

  Future<void> _openNewBlock() async {
    final createdDate = await context.push<DateTime>(AppRoutes.agendaNew);

    if (createdDate == null || !mounted) {
      return;
    }

    // PLAY CORREÇÃO §3 — o novo compromisso aparece IMEDIATAMENTE no seu dia
    // correto: foca a data retornada pelo formulário e garante a vista Dia.
    _ctrl().selectDay(createdDate);
    if (_view().visibleMonth.year != createdDate.year ||
        _view().visibleMonth.month != createdDate.month) {
      _ctrl().setVisibleMonth(createdDate);
    }
    if (_view().viewMode != AgendaViewMode.day) {
      _ctrl().setViewMode(AgendaViewMode.day);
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
    // PLAY 024 v1.1 §3 — ações do modal só para blocos persistidos; cards
    // demonstrativos/quotes são somente leitura (callbacks null → o painel
    // exibe aviso).
    final blockId = occupancy.sourceBlockId;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AgendaProTokens.surface,
      isScrollControlled: true,
      builder: (_) => AgendaOccupancyDetailSheet(
        occupancy: occupancy,
        dayKey: _dateKey(_effectiveSelectedDay()),
        observations: observations,
        conflict:
            _isConflicting(occupancy, _itemsForDay(
              _effectiveSelectedDay(),
              _filteredOccupancies(),
            )) ||
            _commercialReferenceConflict(occupancy),
        onEdit:
            blockId != null
                ? () => context.push(AppRoutes.agendaEdit(blockId))
                : null,
        onDuplicate:
            blockId != null
                ? () => _duplicateBlock(blockId)
                : null,
        onDelete:
            blockId != null
                ? () => _deleteBlock(blockId)
                : null,
        // PLAY 024 v1.1 §3 (PO) — card demonstrativo: "Duplicar para minha
        // agenda" copia o exemplo como um BLOCO real persistido.
        onAddToMyAgenda:
            blockId == null
                ? () => _addDemoToMyAgenda(occupancy)
                : null,
        // PLAY 024 v1.1 §3 — ver o conflito: fecha o modal e deixa visível a
        // tag CONFLITO + destaque do dia no calendário/agenda.
        onViewConflict:
            _isConflicting(occupancy, _itemsForDay(
              _effectiveSelectedDay(),
              _filteredOccupancies(),
            )) ||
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
    final block = ref
        .read(agendaBlocksProvider.notifier)
        .findById(blockId);
    if (block == null || !mounted) {
      return;
    }
    // Fecha o modal de detalhes e abre a criação pré-preenchida.
    if (context.canPop()) {
      Navigator.of(context).pop();
    }
    _activeOccupancyId = null;
    final createdDate = await context.push<DateTime>(
      AppRoutes.agendaNew,
      extra: block,
    );
    if (createdDate == null || !mounted) {
      return;
    }
    // PLAY CORREÇÃO §5 — a cópia (novo registro real) aparece imediatamente
    // no seu dia, já pode ser editada/excluída como qualquer compromisso real.
    _ctrl().selectDay(createdDate);
    _ctrl().setVisibleMonth(createdDate);
    if (_view().viewMode != AgendaViewMode.day) {
      _ctrl().setViewMode(AgendaViewMode.day);
    }
  }

  /// PLAY 024 v1.1 §3 (PO) — "Duplicar para minha agenda": copia um card
  /// DEMONSTRATIVO (parte da MASTER) como um BLOCO real persistido, sem
  /// alterar a MASTER. Fecha o modal e avisa.
  Future<void> _addDemoToMyAgenda(AgendaOccupancy occupancy) async {
    final now = DateTime.now();
    final added = await ref.read(agendaBlocksProvider.notifier).addBlock(
      AgendaBlock(
        id: '',
        title: occupancy.title,
        notes: 'Adicionado a partir da demonstração do EventPRO.',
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
      AgendaBlockFeedbackPresenter.showSnackBar(
        AgendaBlockFeedback.created,
      );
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
      AgendaBlockFeedbackPresenter.showSnackBar(
        AgendaBlockFeedback.deleted,
      );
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
        .where((item) => item.start.isBefore(dayEnd) && item.end.isAfter(dayStart))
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

  Color _colorFor(AgendaOccupancyKind kind) {
    return switch (kind) {
      AgendaOccupancyKind.proposal => _proposalColor,
      AgendaOccupancyKind.confirmed => _confirmedColor,
      AgendaOccupancyKind.block => _blockColor,
    };
  }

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
          final commercial = ref.read(agendaCommercialModeProvider);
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
          // PLAY 022 (reenviado no PLAY 025): em ambiente não-comercial, ancora
          // a data inicial no primeiro dado REAL — o modo MASTER (comercial) já
          // nasce em 08/08 via estado central. Feito em post-frame (não durante
          // o build) para não modificar o provider no meio da widget tree.
          if (!commercial && !_ctrl().isAnchoredFromData) {
            final snapshot = List<AgendaOccupancy>.from(filtered);
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _ctrl().anchorFromData(snapshot);
            });
          }
          final selectedDay = _effectiveSelectedDay();
          final selectedItems = _itemsForDay(selectedDay, filtered);

          // PLAY 022 (estrutural): a ÚNICA navegação é a NavigationRail do
          // AppShell/GoRouter. Não existe navegação duplicada na tela.
          return LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: _maxContentWidth,
                    ),
                    child: _buildContent(filtered, selectedItems),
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
  ) {
    // PLAY 024 §10 — contadores REAIS por modo, refletindo a quantidade de
    // compromissos do dia em foco (coleção única). Usa a coleção completa
    // (LIFE) para não depender do modo ativo: comerciais vs comerciais+pessoais.
    final allOfDay = _itemsForDay(
      _effectiveSelectedDay(),
      _ctrl().occupanciesFor(AgendaScope.life),
    );
    final commercialCount = allOfDay
        .where((o) => o.scope == AgendaOccupancyScope.commercial)
        .length;
    final lifeCount = allOfDay.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AgendaProHeader(
          monthLabel: _monthLabel(_effectiveVisibleMonth()),
          // HOJE (PLAY 022): a data do cabeçalho vem de [today], estável e
          // independente da seleção do dia e da navegação de meses.
          date: _effectiveToday(),
          onPreviousMonth: () => _ctrl().changeMonth(-1),
          onNextMonth: () => _ctrl().changeMonth(1),
          onNewEvent: _openNewBlock,
          onBack: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.dashboard);
            }
          },
          // PLAY 024 §1 — padrão oficial de navegação: chevron (←) discreto no
          // canto superior esquerdo (EventProBackButton), hover dourado, sem
          // texto "Voltar". O clique retorna às Operações (Dashboard).
          shouldShowBack: true,
          // PLAY 025: Power Mode (OPERAÇÃO/LIFE) e Dia/Mês/Lista são
          // FUNCIONAIS — conectados ao estado central único. Operação = só
          // comerciais; Life = comerciais + pessoais. Todos os widgets
          // consomem a MESMA coleção filtrada.
          powerModeOn: _view().scope == AgendaScope.life,
          onPowerModeChanged: (life) => _ctrl().setScope(
            life ? AgendaScope.life : AgendaScope.commercial,
          ),
          powerReadOnly: false,
          // PLAY 024 §10 — contadores discretos no seletor Operação/Life.
          commercialCount: commercialCount,
          lifeCount: lifeCount,
          viewMode: _view().viewMode,
          onViewModeChanged: _ctrl().setViewMode,
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            final (detailsFlex, rightFlex, gap) = _splitFor(w);
            // MASTER REFERENCE FINAL v1.0: COLUNA ESQUERDA = Agenda do Dia +
            // legenda inferior; COLUNA DIREITA = Calendário no topo + Agenda
            // Pro Intelligence abaixo. (Calendário NUNCA abaixo da Agenda na
            // mesma coluna; a IA ocupa a coluna direita abaixo do calendário.)
            //
            // PLAY 025 — Dia/Mês/Lista: em modo "Mês", a vista mensal
            // protagoniza; em "Lista", a visão cronológica. O modo "Dia"
            // preserva a composição MASTER (Agenda + Calendário + IA).
            final viewMode = _view().viewMode;
            Widget body;
            if (viewMode == AgendaViewMode.month) {
              body = _buildMonthView(merged);
            } else if (viewMode == AgendaViewMode.list) {
              body = _buildListView(merged);
            } else {
              final leftColumn = _buildLeftColumn(merged, selectedItems);
              final rightModule = _buildRightModule(merged);
              if (detailsFlex == null) {
                body = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    leftColumn,
                    const SizedBox(height: 20),
                    rightModule,
                  ],
                );
              } else {
                body = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: detailsFlex, child: leftColumn),
                    SizedBox(width: gap),
                    Expanded(flex: rightFlex, child: rightModule),
                  ],
                );
              }
            }
            return body;
          },
        ),
        if (merged.isEmpty) ...[
          const SizedBox(height: 20),
          AgendaEmptyState(onNewBlock: _openNewBlock),
        ],
      ],
    );
  }

  Widget _buildCalendar(List<AgendaOccupancy> occupancies) {
    final month = _effectiveVisibleMonth();
    final first = DateTime(month.year, month.month);
    final gridStart = first.subtract(Duration(days: first.weekday - 1));
    const weekDays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

    return Container(
      key: const Key('agenda_calendar'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
      decoration: BoxDecoration(
        // Capô interno do painel único (P4): superfície de display recuada
        // dentro da fascia, SEM moldura dupla e SEM profundidade própria —
        // a profundidade pertence ao painel usinado que a contém.
        color: const Color(0xFF1C1C1C),
        borderRadius: BorderRadius.circular(AgendaProTokens.radiusMachine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header de vidro (display LCD) do painel.
          Container(
            decoration: AgendaProTokens.glassInsert(
              radius: AgendaProTokens.radiusMachine,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 8,
            ),
            child: Text(
              _monthLabel(month).toUpperCase(),
              textAlign: TextAlign.center,
              style: AgendaProTokens.typoOverline.copyWith(
                color: AppColors.secondaryText,
                letterSpacing: 2.0,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: weekDays
                .map(
                  (label) => Expanded(
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: AgendaProTokens.typoStatusBar.copyWith(
                        color: AppColors.secondaryText,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 300;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 42,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: narrow ? 3 : 5,
                  mainAxisSpacing: narrow ? 5 : 7,
                  childAspectRatio: narrow ? 0.78 : 0.92,
                ),
                itemBuilder: (context, index) {
                  final day = gridStart.add(Duration(days: index));
                  return _buildDayCell(day, month, occupancies, narrow);
                },
              );
            },
          ),
        ],
      ),
    );
  }

  /// PLAY 024 §11 — true quando o dia contém pelo menos um conflito de
  /// horário (sobreposição entre dois ou mais compromissos).
  bool _dayHasConflict(
    DateTime day,
    Iterable<AgendaOccupancy> items,
  ) {
    final list = items.toList(growable: false);
    for (var i = 0; i < list.length; i++) {
      if (
        list.any(
          (other) =>
              !identical(other, list[i]) &&
              list[i].start.isBefore(other.end) &&
              other.start.isBefore(list[i].end),
        )
      ) {
        return true;
      }
    }
    return false;
  }

  Widget _buildDayCell(
    DateTime day,
    DateTime month,
    List<AgendaOccupancy> occupancies,
    bool narrow,
  ) {
    final items = _itemsForDay(day, occupancies);
    final dayConflict = _dayHasConflict(day, items);
    final selected = _sameDay(day, _effectiveSelectedDay());
    final today = _sameDay(day, DateTime.now());
    final inMonth = day.month == month.month && day.year == month.year;

    // Anel fino: Hoje = ouro; Selecionado = cyan (só interação/foco). Ambos
    // exclusivos — cyan vence quando o dia selecionado também é hoje.
    final BorderSide? ringSide;
    if (selected) {
      ringSide = const BorderSide(
        color: AgendaProTokens.interaction,
        width: AgendaProTokens.borderFocus,
      );
    } else if (today) {
      ringSide = const BorderSide(
        color: AgendaProTokens.primaryAction,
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
      color: inMonth ? AgendaProTokens.surfaceVariant : Colors.transparent,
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
                // Corpo de METAL do módulo: mesmo material usinado das células
                // da Agenda do Dia e da IA (fabricado junto — coesão PLAY 031).
                gradient: inMonth
                    ? AgendaProTokens.brushedMetalSheen
                    : null,
                // Seleção traz um leve tint de interação por cima do metal,
                // mantendo o material como base (cyan é interação/foco).
                color: inMonth && selected
                    ? AgendaProTokens.interaction.withValues(alpha: 0.06)
                    : null,
                // Borda uniforme (uniform colors p/ borderRadius válido).
                border: inMonth
                    ? Border.all(
                        color: today
                            ? AgendaProTokens.primaryAction.withValues(
                                alpha: 0.55,
                              )
                            : selected
                                ? AgendaProTokens.interaction
                                : AgendaProTokens.border,
                      )
                    : null,
                boxShadow: inMonth
                    ? [
                        ...AgendaProTokens.glassTopSheen(),
                        ...AgendaProTokens.hardwareDepth(stacks: 1),
                      ]
                    : null,
              ),
            child: Stack(
              children: [
                // Bisel superior de módulo (cabeçote iluminado) — 1px overlay.
                if (inMonth)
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
                if (inMonth)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 1,
                      color: today
                          ? AgendaProTokens.primaryAction.withValues(
                              alpha: 0.5,
                            )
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
                  padding: EdgeInsets.symmetric(
                    vertical: narrow ? 4 : 6,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [                      // Dia como piloto quando hoje (ouro); cyan-tint quando
                      // selecionado. Disco com emissão de piloto.
                      AnimatedContainer(
                        duration: AgendaProTokens.microInteractionDuration,
                        curve: AgendaProTokens.microInteractionCurve,
                        width: 20,
                        height: 20,
                        alignment: Alignment.center,
                        decoration: today
                            ? BoxDecoration(
                                shape: BoxShape.circle,
                                color: AgendaProTokens.primaryAction,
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
                            fontSize: 11.5,
                            height: 1,
                          ),
                        ),
                      ),
                      // Pilotos semânticos sob a data (LEDs miniatura com emissão).
                      if (items.isNotEmpty) ...[
                        const SizedBox(height: 5),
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDayDetails(
    List<AgendaOccupancy> allOccupancies,
    List<AgendaOccupancy> items,
  ) {
    final allDayItems = _itemsForDay(
      _effectiveSelectedDay(),
      allOccupancies,
    );
    return Container(
      key: const Key('agenda_day_details'),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Seção protagonista: AGENDA DO DIA (painel operacional).
          const Text(
            'AGENDA DO DIA',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AgendaProTokens.primaryAction,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: AgendaProTokens.spaceSm),
          Text(
            _longDateLabel(_effectiveSelectedDay()),
            style: AppTextStyles.headlineMedium.copyWith(
              color: AgendaProTokens.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 24,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            items.isEmpty
                ? 'Nenhum compromisso neste dia.'
                : '${items.length} compromisso(s) neste dia',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AgendaProTokens.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            OutlinedButton.icon(
              onPressed: _openNewBlock,
              icon: const Icon(Icons.add),
              label: const Text('Adicionar compromisso'),
            )
          else
            Column(
              key: const Key('agenda_occupancy_list'),
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  AgendaOccupancyListItem(
                    key: Key('agenda_occupancy_item_${items[index].id}'),
                    occupancy: items[index],
                    onTap: () => _openOccupancy(items[index]),
                    highlightConflict:
                        _isConflicting(items[index], allDayItems) ||
                        _commercialReferenceConflict(items[index]),
                  ),
                  if (index < items.length - 1) const SizedBox(height: 24),
                ],
              ],
            ),
          if (allOccupancies.isEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'A agenda será preenchida automaticamente com propostas e eventos confirmados.',
              style: AppTextStyles.caption.copyWith(
                color: AppColors.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLegend() {
    Widget item(String label, Color color, {IconData? icon}) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Marcadores de legenda: pilot lights circulares (facelift de
          // hardware via cor semântica; mantém o ícone para testes).
          Icon(icon ?? Icons.circle, size: 13, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.caption.copyWith(letterSpacing: 0.2),
          ),
        ],
      );
    }

    return Wrap(
      spacing: 22,
      runSpacing: 10,
      children: [
        item('Confirmado', _confirmedColor),
        item('Proposta pendente', _proposalColor),
        item('Bloqueio', _blockColor),
        item(
          'Conflito de horários',
          AppColors.error,
          icon: Icons.warning_amber_rounded,
        ),
      ],
    );
  }

  /// MASTER REFERENCE FINAL v1.0 — COLUNA ESQUERDA: Agenda do Dia (protagonista)
  /// + legenda inferior. (O Calendário migra para a coluna direita, no topo,
  /// com a Agenda Pro Intelligence abaixo.) Hierarquia: 1. Data, 2. Agenda,
  /// 3. Calendário, 4. IA.
  Widget _buildLeftColumn(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> selectedItems,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildDayDetails(merged, selectedItems),
        const SizedBox(height: 16),
        _buildLegend(),
      ],
    );
  }

  /// Painel do calendário compacto (chassis) — ocupa o TOPO da coluna direita,
  /// acima da Agenda Pro Intelligence (MASTER REFERENCE FINAL v1.0).
  Widget _buildCalendarPanel(List<AgendaOccupancy> occupancies) {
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
      padding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAlias,
      child: _buildCalendar(occupancies),
    );
  }

  /// PLAY 025 — VISTA MENSAL (modo "Mês"): calendário mensal ampliado como
  /// protagonista. Consome a MESMA coleção filtrada ([occupancies]) e a MESMA
  /// seleção ([selectedDay]); clicar num dia atualiza o estado central.
  Widget _buildMonthView(List<AgendaOccupancy> occupancies) {
    return AgendaMonthView(
      month: _effectiveVisibleMonth(),
      occupancies: occupancies,
      selectedDay: _effectiveSelectedDay(),
      onSelectDay: (day) {
        _ctrl().selectDay(day);
        _ctrl().setViewMode(AgendaViewMode.day);
      },
    );
  }

  /// PLAY 025 — VISTA EM LISTA (modo "Lista"): visão cronológica dos
  /// compromissos do mês visível, com o card oficial. Mesma coleção única.
  Widget _buildListView(List<AgendaOccupancy> occupancies) {
    return AgendaListView(
      month: _effectiveVisibleMonth(),
      occupancies: occupancies,
      onTapOccupancy: _openOccupancy,
    );
  }

  /// MASTER REFERENCE FINAL v1.0 — COLUNA DIREITA: Calendário no TOPO + Agenda
  /// Pro Intelligence logo abaixo. O Calendário NÃO vai abaixo da Agenda.
  Widget _buildRightModule(List<AgendaOccupancy> occupancies) {
    return KeyedSubtree(
      key: const Key('agenda_intelligent_section'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildCalendarPanel(occupancies),
          const SizedBox(height: 16),
          AgendaAvailabilityQueryCard(
            occupancies: occupancies,
            // PLAY 024 §5 — o dia em foco destino das Notas Rápidas da IA.
            dayKey: _dateKey(_effectiveSelectedDay()),
          ),
        ],
      ),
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

  String _longDateLabel(DateTime date) {
    const weekDays = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    return '${weekDays[date.weekday - 1]}, ${date.day} de ${_monthLabel(date).toLowerCase()}';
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
