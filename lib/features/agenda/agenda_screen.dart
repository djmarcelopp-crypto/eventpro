import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import 'agenda_block_feedback.dart';
import 'models/agenda_occupancy.dart';
import 'providers/agenda_blocks_provider.dart';
import 'providers/agenda_occupancy_provider.dart';
import 'widgets/agenda_availability_query_card.dart';
import 'widgets/agenda_empty_state.dart';
import 'widgets/agenda_occupancy_list_item.dart';

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

enum _AgendaFilter { all, confirmed, proposals, blocks }

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  static const _maxContentWidth = 1480.0;
  static const _proposalColor = AppColors.warning;
  static const _confirmedColor = AppColors.success;
  static const _blockColor = Color(0xFF9E9E9E);

  DateTime? _visibleMonth;
  DateTime? _selectedDay;
  _AgendaFilter _filter = _AgendaFilter.all;

  Future<void> _openNewBlock() async {
    final created = await context.push<bool>(AppRoutes.agendaNew);

    if (created == true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        AgendaBlockFeedbackPresenter.showSnackBar(AgendaBlockFeedback.created);
      });
    }
  }

  void _openOccupancy(AgendaOccupancy occupancy) {
    final quoteId = occupancy.sourceQuoteId;
    if (quoteId != null) {
      context.push(AppRoutes.quotesDetail(quoteId));
      return;
    }

    final blockId = occupancy.sourceBlockId;
    if (blockId != null) {
      context.push(AppRoutes.agendaDetail(blockId));
    }
  }

  void _ensureInitialDate(List<AgendaOccupancy> occupancies) {
    if (_visibleMonth != null && _selectedDay != null) return;
    final base = occupancies.isNotEmpty
        ? occupancies.first.start
        : DateTime.now();
    _visibleMonth = DateTime(base.year, base.month);
    _selectedDay = DateTime(base.year, base.month, base.day);
  }

  void _changeMonth(int offset) {
    final current = _visibleMonth!;
    final next = DateTime(current.year, current.month + offset);
    setState(() {
      _visibleMonth = next;
      _selectedDay = next;
    });
  }

  void _selectToday() {
    final now = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(now.year, now.month);
      _selectedDay = DateTime(now.year, now.month, now.day);
    });
  }

  bool _matchesFilter(AgendaOccupancy occupancy) {
    return switch (_filter) {
      _AgendaFilter.all => true,
      _AgendaFilter.confirmed =>
        occupancy.kind == AgendaOccupancyKind.confirmed,
      _AgendaFilter.proposals => occupancy.kind == AgendaOccupancyKind.proposal,
      _AgendaFilter.blocks => occupancy.kind == AgendaOccupancyKind.block,
    };
  }

  List<AgendaOccupancy> _itemsForDay(
    DateTime day,
    List<AgendaOccupancy> occupancies, {
    bool applyFilter = true,
  }) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    Iterable<AgendaOccupancy> items = occupancies.where(
      (item) => item.start.isBefore(dayEnd) && item.end.isAfter(dayStart),
    );
    if (applyFilter) {
      items = items.where(_matchesFilter);
    }
    return items.toList(growable: false);
  }

  bool _hasConflict(List<AgendaOccupancy> items) {
    for (var first = 0; first < items.length; first++) {
      for (var second = first + 1; second < items.length; second++) {
        if (items[first].start.isBefore(items[second].end) &&
            items[second].start.isBefore(items[first].end)) {
          return true;
        }
      }
    }
    return false;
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

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Voltar',
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.dashboard);
            }
          },
        ),
        title: Text(
          'Agenda',
          style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
        ),
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.white,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('agenda_new_block_button'),
            icon: const Icon(Icons.add),
            tooltip: 'Novo compromisso ou bloqueio',
            onPressed: _openNewBlock,
          ),
        ],
      ),
      body: occupancyAsync.when(
        data: (occupancies) {
          _ensureInitialDate(occupancies);
          final selectedItems = _itemsForDay(_selectedDay!, occupancies);

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 40),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxContentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildToolbar(),
                    const SizedBox(height: 18),
                    _buildFilters(occupancies),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 1080;
                        final calendar = _buildCalendar(occupancies);
                        final details = _buildDayDetails(
                          occupancies,
                          selectedItems,
                        );
                        if (!wide) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              calendar,
                              const SizedBox(height: 20),
                              details,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 7, child: calendar),
                            const SizedBox(width: 20),
                            Expanded(flex: 3, child: details),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    _buildLegend(),
                    const SizedBox(height: 24),
                    _buildIntelligentSection(occupancies),
                    if (occupancies.isEmpty) ...[
                      const SizedBox(height: 20),
                      AgendaEmptyState(onNewBlock: _openNewBlock),
                    ],
                  ],
                ),
              ),
            ),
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
    );
  }

  Widget _buildToolbar() {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 12,
      spacing: 16,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.outlined(
              key: const Key('agenda_previous_month_button'),
              tooltip: 'Mês anterior',
              onPressed: () => _changeMonth(-1),
              icon: const Icon(Icons.chevron_left),
            ),
            SizedBox(
              width: 210,
              child: Text(
                _monthLabel(_visibleMonth!),
                textAlign: TextAlign.center,
                style: AppTextStyles.headlineMedium.copyWith(fontSize: 22),
              ),
            ),
            IconButton.outlined(
              key: const Key('agenda_next_month_button'),
              tooltip: 'Próximo mês',
              onPressed: () => _changeMonth(1),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              key: const Key('agenda_today_button'),
              onPressed: _selectToday,
              icon: const Icon(Icons.today_outlined),
              label: const Text('Hoje'),
            ),
            FilledButton.icon(
              key: const Key('agenda_new_commitment_button'),
              onPressed: _openNewBlock,
              icon: const Icon(Icons.add),
              label: const Text('Novo compromisso'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildFilters(List<AgendaOccupancy> occupancies) {
    int countFor(_AgendaFilter filter) {
      return occupancies.where((item) {
        return switch (filter) {
          _AgendaFilter.all => true,
          _AgendaFilter.confirmed => item.kind == AgendaOccupancyKind.confirmed,
          _AgendaFilter.proposals => item.kind == AgendaOccupancyKind.proposal,
          _AgendaFilter.blocks => item.kind == AgendaOccupancyKind.block,
        };
      }).length;
    }

    Widget chip(_AgendaFilter filter, String label, Key key) {
      return ChoiceChip(
        key: key,
        selected: _filter == filter,
        onSelected: (_) => setState(() => _filter = filter),
        avatar: _filter == filter ? const Icon(Icons.check, size: 17) : null,
        label: Text('$label (${countFor(filter)})'),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        chip(_AgendaFilter.all, 'Todos', const Key('agenda_filter_all')),
        chip(
          _AgendaFilter.confirmed,
          'Confirmados',
          const Key('agenda_filter_confirmed'),
        ),
        chip(
          _AgendaFilter.proposals,
          'Propostas',
          const Key('agenda_filter_proposals'),
        ),
        chip(
          _AgendaFilter.blocks,
          'Bloqueios',
          const Key('agenda_filter_blocks'),
        ),
      ],
    );
  }

  Widget _buildCalendar(List<AgendaOccupancy> occupancies) {
    final month = _visibleMonth!;
    final first = DateTime(month.year, month.month);
    final gridStart = first.subtract(Duration(days: first.weekday - 1));
    const weekDays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

    return Container(
      key: const Key('agenda_calendar'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: weekDays
                .map(
                  (label) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.titleSmall.copyWith(
                          color: AppColors.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(growable: false),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 720;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 42,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: narrow ? 0.72 : 1.05,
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

  Widget _buildDayCell(
    DateTime day,
    DateTime month,
    List<AgendaOccupancy> occupancies,
    bool narrow,
  ) {
    final items = _itemsForDay(day, occupancies);
    // Conflito é calculado sobre TODOS os compromissos do dia, independente
    // do filtro ativo, para que sobreposições entre estados diferentes
    // (ex.: Confirmado × Proposta) permaneçam sinalizadas em qualquer filtro.
    final allItems = _itemsForDay(day, occupancies, applyFilter: false);
    final selected = _sameDay(day, _selectedDay!);
    final today = _sameDay(day, DateTime.now());
    final inMonth = day.month == month.month && day.year == month.year;
    final conflict = _hasConflict(allItems);
    final borderColor = conflict
        ? AppColors.error
        : selected
        ? AppColors.primary
        : AppColors.border;

    return Material(
      color: selected
          ? AppColors.primary.withValues(alpha: 0.13)
          : inMonth
          ? AppColors.surfaceVariant
          : AppColors.background.withValues(alpha: 0.38),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: borderColor, width: selected ? 2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('agenda_day_${_dateKey(day)}'),
        onTap: () => setState(() => _selectedDay = day),
        child: Padding(
          padding: EdgeInsets.all(narrow ? 5 : 8),
          // scaleDown keeps the cell contents from overflowing when the grid
          // gives the calendar cells less height than the content needs
          // (e.g. narrow layouts), avoiding RenderFlex overflow exceptions.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.topLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 25,
                      height: 25,
                      alignment: Alignment.center,
                      decoration: today
                          ? const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            )
                          : null,
                      child: Text(
                        '${day.day}',
                        style: AppTextStyles.titleSmall.copyWith(
                          color: today
                              ? AppColors.background
                              : inMonth
                              ? AppColors.white
                              : AppColors.secondaryText,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (conflict) ...[
                      const SizedBox(width: 6),
                      const Tooltip(
                        message: 'Conflito de horários',
                        child: Icon(
                          Icons.warning_amber_rounded,
                          size: 17,
                          color: AppColors.error,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                ...items.take(narrow ? 1 : 2).map((item) {
                  final color = _colorFor(item.kind);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(5),
                      border: Border(left: BorderSide(color: color, width: 3)),
                    ),
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: color,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }),
                if (items.length > (narrow ? 1 : 2))
                  Text(
                    '+${items.length - (narrow ? 1 : 2)} compromisso(s)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.secondaryText,
                      fontWeight: FontWeight.w600,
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
    // Conflito considera TODOS os compromissos do dia selecionado, mesmo os
    // ocultos pelo filtro, para manter o alerta ao navegar entre filtros.
    final allDayItems = _itemsForDay(
      _selectedDay!,
      allOccupancies,
      applyFilter: false,
    );
    final conflict = _hasConflict(allDayItems);
    return Container(
      key: const Key('agenda_day_details'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _longDateLabel(_selectedDay!),
            style: AppTextStyles.headlineMedium.copyWith(fontSize: 20),
          ),
          const SizedBox(height: 5),
          Text(
            items.isEmpty
                ? 'Nenhum compromisso neste dia.'
                : '${items.length} compromisso(s) neste dia',
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
          if (conflict) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.5),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.warning_amber_rounded, color: AppColors.error),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Atenção: existem horários sobrepostos neste dia.',
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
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
                  ),
                  if (index < items.length - 1) const SizedBox(height: 10),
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
          Icon(icon ?? Icons.circle, size: 14, color: color),
          const SizedBox(width: 6),
          Text(label, style: AppTextStyles.caption),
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

  /// Collapsible "Agenda Inteligente" section. Starts collapsed and only
  /// opens through an explicit tap on its header; expanding never triggers a
  /// query — the [AgendaAvailabilityQueryCard] still only runs a lookup when
  /// the user taps "Consultar".
  Widget _buildIntelligentSection(List<AgendaOccupancy> occupancies) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        key: const Key('agenda_intelligent_section'),
        initiallyExpanded: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        collapsedShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
        backgroundColor: AppColors.surface,
        collapsedBackgroundColor: AppColors.surface,
        iconColor: AppColors.secondaryText,
        collapsedIconColor: AppColors.secondaryText,
        tilePadding: const EdgeInsets.symmetric(horizontal: 18),
        childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
        title: Text('Agenda Inteligente', style: AppTextStyles.titleMedium),
        subtitle: Text(
          'Pergunte sobre a disponibilidade da agenda em português.',
          style: AppTextStyles.bodyMedium,
        ),
        onExpansionChanged: (_) {
          // Expanding must NOT trigger any query. Intentionally empty: the
          // lookup only happens via AgendaAvailabilityQueryCard's "Consultar".
        },
        children: [AgendaAvailabilityQueryCard(occupancies: occupancies)],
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
