import 'dart:math' as math;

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
import 'new_agenda_block_screen.dart';
import 'providers/agenda_block_clock_provider.dart';
import 'providers/agenda_blocks_provider.dart';
import 'providers/agenda_occupancy_provider.dart';
import 'providers/agendapro_demo_provider.dart';
import 'providers/agendapro_view_state_provider.dart';
import 'utils/agenda_calendar_builder.dart';
import 'utils/agenda_upcoming_events.dart';
import 'widgets/agenda_ambient_rings.dart';
import 'widgets/agenda_day_sheet.dart';
import 'widgets/agenda_empty_state.dart';
import 'widgets/agenda_list_view.dart';
import 'widgets/agenda_month_view.dart';
import 'widgets/agenda_occupancy_detail_sheet.dart';
import 'widgets/agenda_pro_header.dart';
import 'widgets/agenda_quick_ask_bar.dart';
import 'widgets/agenda_upcoming_events_card.dart';
import 'widgets/agenda_view_mode_toggle.dart';

class AgendaScreen extends ConsumerStatefulWidget {
  const AgendaScreen({super.key});

  @override
  ConsumerState<AgendaScreen> createState() => _AgendaScreenState();
}

class _AgendaScreenState extends ConsumerState<AgendaScreen> {
  static const _maxContentWidth = 1560.0;

  /// MASTER REFERENCE — CAIXA DE CONTEÚDO medida em `agenda opperai.png`
  /// (1586×992): o conteúdo começa em x46 e termina em x1553 (1507px) e vai de
  /// y14 a y971 (957px).
  ///
  /// A caixa continua limitada em LARGURA (1560px) para não esticar as colunas
  /// numa janela muito larga. A ALTURA, porém, é reduzida apenas o suficiente
  /// para a composição não virar uma torre: a RECOMPOSIÇÃO empilha QUATRO
  /// painéis em duas colunas (Agenda do Dia + Próximos Eventos à esquerda;
  /// Calendário + DJ PRO AI à direita), então a vertical é o recurso escasso —
  /// travar a altura na proporção de 3 painéis custaria, numa janela de 982px,
  /// os ~40px que faltam para o terceiro compromisso aparecer inteiro. Daí a
  /// razão ser mais generosa (1560×1083), preservando o teto que evita o vazio
  /// interno numa janela muito alta.
  static const double _masterContentAspect = 1560 / 1083;
  // MASTER REFERENCE FINAL v1.0 — cores dos estados dos cards.
  static const _proposalColor = Color(0xFFD4AF37); // âmbar (proposta)
  static const _confirmedColor = Color(0xFF34C759); // verde
  static const _blockColor = Color(0xFF8E8E8E); // cinza

  /// RECOMPOSIÇÃO VISUAL (homologação pela MASTER `agenda opperai.png`):
  ///
  ///   ESQUERDA → AGENDA DO DIA (topo) + PRÓXIMOS EVENTOS (base)
  ///   DIREITA  → CALENDÁRIO grande + DJ PRO AI COMPLETA
  ///
  /// A largura da DIREITA é DERIVADA — não arbitrada em porcentagem — para o
  /// calendário ter presença de elemento protagonista (coluna >= 560px, com
  /// células de ~62-80px, contra 66px da referência) e para o DJ PRO AI
  /// respirar. A ESQUERDA recebe todo o restante, mantendo Agenda do Dia e
  /// Próximos Eventos largos. Abaixo de 860px recompõe empilhando.
  static const double _rightColumnShare = 0.42;
  static const double _rightColumnMin = 560.0;
  static const double _rightColumnMax = 720.0;
  static const double _columnGapWide = 18.0;
  static const double _columnGapMedium = 16.0;

  /// Larguras MEDIDAS (px) das duas colunas: (esquerda, direita, vão).
  /// (0, 0, 0) na composição empilhada.
  static (double, double, double) _splitFor(double width) {
    if (width < 860) return (0, 0, 0);
    var right = (width * _rightColumnShare)
        .clamp(_rightColumnMin, _rightColumnMax)
        .toDouble();
    final gap = width >= 1220 ? _columnGapWide : _columnGapMedium;
    // Proteção da ÁREA PRINCIPAL: em janelas estreitas o piso da coluna de
    // controle (560px, necessário para o calendário protagonista) poderia
    // deixar a ESQUERDA menor que ela — o inverso da composição. Nesses casos
    // as duas colunas dividem o espaço (a ESQUERDA nunca fica menor); em
    // 1280px ou mais o piso continua valendo e o calendário mantém o tamanho.
    right = math.min(right, (width - gap) * 0.5);
    return (width - right - gap, right, gap);
  }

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
  Future<AgendaBlockCreationResult?> _pushNewBlockRoute({
    Object? extra,
  }) {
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
            notes: 'Adicionado a partir da demonstração do OPPERAI.',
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
                // (agenda opperai.png, 1586×992): o conteúdo começa em x46 e
                // termina em x1552 (margem esquerda 46, direita 34), com o
                // topo em y14 e o rodapé em y971 (margem inferior 21).
                const padding = EdgeInsets.fromLTRB(46, 14, 34, 21);
                // A composição é reproduzida na PROPORÇÃO da MASTER: a largura
                // cresce até 1560px e a altura acompanha a MESMA razão
                // (1,575). Numa janela mais alta do que a proporção permite, a
                // caixa é CENTRADA — nunca esticada (é o que mantém o
                // calendário, o painel do dia e os três blocos da direita nas
                // medidas da referência em qualquer tamanho de janela).
                final availWidth = math.max(
                  constraints.maxWidth - padding.horizontal,
                  0.0,
                );
                final availHeight = math.max(
                  constraints.maxHeight - padding.vertical,
                  0.0,
                );
                final contentWidth = math.min(availWidth, _maxContentWidth);
                final contentHeight = math.min(
                  availHeight,
                  contentWidth / _masterContentAspect,
                );
                return Padding(
                  padding: padding,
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
        final wide = outer.maxWidth >= 860;
        final (_, rightColumnWidth, _) = _splitFor(outer.maxWidth);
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
              // §6 — botão "Hoje": devolve a seleção à DATA ATUAL do sistema,
              // funcionando mesmo após navegar para outro mês/data.
              onToday: () => _ctrl().selectToday(),
              onNewEvent: _openNewBlock,
              onBack: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go(AppRoutes.dashboard);
                }
              },
              // PLAY 024 §1 — padrão oficial de navegação: chevron (←) discreto
              // no canto superior esquerdo (EventProBackButton), hover dourado,
              // sem texto "Voltar". O clique retorna às Operações (Dashboard).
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
              // Fonte de dados: REAL (default) x MASTER demonstrativo. Reativo.
              commercialSource: ref.watch(agendaCommercialModeProvider),
              onSourceChanged: (commercial) => ref
                  .read(agendaCommercialModeProvider.notifier)
                  .setCommercial(commercial),
              // A navegação de mês da faixa B nasce na COLUNA DO CALENDÁRIO —
              // por isso o cabeçalho recebe a MESMA largura calculada para ela.
              rightColumnWidth: wide ? rightColumnWidth : null,
            ),
            SizedBox(height: wide ? _bodyGapWide : 18),
            // O CORPO consome exatamente o espaço que sobrou do cabeçalho — é o
            // que faz as DUAS colunas preencherem a vertical da página.
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.maxHeight;
                  final (leftWidth, rightColumnWidth, gap) = _splitFor(w);
                  // PLAY 025 — Dia/Mês/Lista: em modo "Mês", a vista mensal
                  // protagoniza; em "Lista", a visão cronológica. O modo "Dia"
                  // preserva a composição MASTER (Agenda + Calendário + IA).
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
                      viewMode == AgendaViewMode.list) {
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          viewMode == AgendaViewMode.month
                              ? _buildMonthView(merged)
                              : _buildListView(merged),
                          ...emptyState,
                        ],
                      ),
                    );
                  }

                  if (leftWidth <= 0) {
                    // Composição empilhada (telas estreitas): AGENDA DO DIA →
                    // PRÓXIMOS EVENTOS → CALENDÁRIO → DJ PRO AI, rolando como
                    // uma página. Nada é reduzido nem removido.
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildDaySection(merged, selectedItems),
                          const SizedBox(height: 18),
                          AgendaUpcomingEventsCard(
                            events: upcomingEvents,
                            onTapEvent: _openOccupancy,
                            onViewAll: () => _ctrl().setViewMode(
                              AgendaViewMode.list,
                            ),
                          ),
                          const SizedBox(height: 18),
                          _buildCalendarPanel(merged),
                          const SizedBox(height: 18),
                          AgendaQuickAskBar(
                            clock: ref.read(agendaBlockClockProvider),
                            fallbackDay: _effectiveSelectedDay(),
                          ),
                          ...emptyState,
                        ],
                      ),
                    );
                  }

                  // DUAS COLUNAS (desktop) — a composição da homologação:
                  //
                  //   ESQUERDA  AGENDA DO DIA (topo) + PRÓXIMOS EVENTOS (base)
                  //   DIREITA   CALENDÁRIO grande + DJ PRO AI completa
                  //
                  // Cada coluna consome EXATAMENTE a altura disponível: a
                  // esquerda distribui Agenda do Dia e Próximos Eventos (é o
                  // próximo que absorve a sobra, no lugar do vazio que existia);
                  // a direita dá ao calendário a maior parte da coluna e à IA a
                  // área que sobra — com a IA crescendo quando a resposta é
                  // longa, sem cortar nada.
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _buildLeftColumn(
                          merged,
                          selectedItems,
                          upcomingEvents,
                          availableHeight: h,
                        ),
                      ),
                      SizedBox(width: gap),
                      SizedBox(
                        width: rightColumnWidth,
                        child: _buildRightModule(
                          merged,
                          availableHeight: h,
                          availableWidth: rightColumnWidth,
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

  /// Vão entre o cabeçalho e o corpo na composição wide. A MASTER encosta o
  /// painel do calendário (y147) no fim da faixa B (y149): vão zero.
  static const double _bodyGapWide = 0.0;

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
    final monthFont = ((track + 20) / 26).clamp(19.0, 26.0);
    final monthBox = (monthFont * 1.6).clamp(27.0, 40.0);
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
        color: const Color(0xFF1C1C1C),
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
                itemCount: 42,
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
                  return _buildDayCell(
                    day,
                    month,
                    occupancies,
                    cellExtent,
                  );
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
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            _calendarNavButton(
              key: const Key('agenda_calendar_previous_month'),
              icon: Icons.chevron_left,
              tooltip: 'Mês anterior',
              onPressed: () => _ctrl().changeMonth(-1),
            ),
            Expanded(
              child: Text(
                // MASTER: o display do mês é CAIXA MISTA ("Novembro 2026") e o
                // segundo maior texto do painel — centralizado no visor.
                _monthLabel(month),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AgendaProTokens.typoOverline.copyWith(
                  color: AppColors.secondaryText,
                  fontSize: metrics.monthFont,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.4,
                  height: 1.35,
                ),
              ),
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
            child: Icon(
              icon,
              size: 20,
              color: AgendaProTokens.primaryAction,
            ),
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
    final discSize = (cellExtent * 0.42).clamp(20.0, 34.0);
    final numberSize = (discSize * 0.58).clamp(11.5, 18.5);
    final pilotsGap = cellExtent >= 70 ? 7.0 : 5.0;
    final narrow = cellExtent < 46;

    // Anel fino: Hoje = ouro; Selecionado = cyan (só interação/foco). Ambos
    // exclusivos — cyan vence quando o dia selecionado também é hoje.
    // §7 — SELECIONADO = contorno DOURADO discreto (padrão OPPERAI), evitando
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
              gradient: inMonth ? AgendaProTokens.brushedMetalSheen : null,
              // Seleção traz um leve tint de interação por cima do metal,
              // mantendo o material como base (cyan é interação/foco).
              color: inMonth && selected
                  ? AgendaProTokens.primaryAction.withValues(alpha: 0.10)
                  : null,
              // Borda uniforme (uniform colors p/ borderRadius válido).
              border: inMonth
                  ? Border.all(
                      color: today
                          ? AgendaProTokens.primaryAction.withValues(
                              alpha: 0.55,
                            )
                          : selected
                          ? AgendaProTokens.primaryAction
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

  Widget _buildDayDetails(
    List<AgendaOccupancy> allOccupancies,
    List<AgendaOccupancy> items, {
    double? maxHeight,
  }) {
    final selectedDay = _effectiveSelectedDay();
    final allDayItems = _itemsForDay(selectedDay, allOccupancies);
    // Conflito é decisão da TELA (regra de apresentação já existente); a folha
    // só recebe QUEM deve exibir a tag — ela não julga sobreposição.
    final conflictIds = <String>{
      for (final item in items)
        if (_isConflicting(item, allDayItems) ||
            _commercialReferenceConflict(item))
          item.id,
    };
    // A FOLHA em si: apresentação pura — recebe os compromissos do dia, quem
    // tem CONFLITO, o relógio da tela e a ação do dia livre.
    final sheet = AgendaDaySheet(
      day: selectedDay,
      items: items,
      conflictIds: conflictIds,
      onTapEvent: _openOccupancy,
      now: ref.read(agendaBlockClockProvider)(),
      emptyAction: OutlinedButton.icon(
        onPressed: _openNewBlock,
        icon: const Icon(Icons.add),
        label: const Text('Adicionar compromisso'),
      ),
    );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [        // Faixa de título do painel: AGENDA DO DIA à esquerda e, à direita, a
        // DATA da folha + a contagem (a data é o timbre da agenda do dia; a
        // contagem é do painel, não um subtítulo — a data por extenso vive no
        // cabeçalho).
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // MASTER: cada painel abre com o selo dourado de 27×27 (x73→99)
            // e o título começa 21px depois dele (x121).
            AgendaProTokens.panelGlyph(Icons.event_note),
            const SizedBox(width: 21),
            // Título e contagem ELIPSAM em vez de estourar quando a coluna
            // esquerda é estreita (janela pequena ou fonte resolvida larga): a
            // faixa de título nunca quebra o painel.
            const Expanded(
              child: Text(
                'AGENDA DO DIA',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AgendaProTokens.typoPanelTitle,
              ),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                _sheetDateLabel(selectedDay),
                key: const Key('agenda_day_sheet_date'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AgendaProTokens.typoSheetDate,
              ),
            ),
            const SizedBox(width: 10),
            Container(
              width: 3,
              height: 3,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AgendaProTokens.textMuted,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                items.isEmpty ? 'Nenhum evento' : _eventCountLabel(items.length),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AgendaProTokens.typoPanelCounter,
              ),
            ),
          ],
        ),
        // MASTER: do título (y253) ao topo do primeiro card (y292) são 39px —
        // recozido na RECOMPOSIÇÃO para a folha começar logo abaixo do título.
        const SizedBox(height: 18),
        // A FOLHA DO DIA é a área de trabalho: recebe TODO o espaço que resta
        // no painel depois do cabeçalho e converte horário em posição vertical.
        // Sem teto (composição empilhada) usa a altura de fallback — a folha
        // nunca fica com altura indefinida.
        if (maxHeight == null)
          SizedBox(height: AgendaDaySheet.fallbackHeight, child: sheet)
        else
          Expanded(child: sheet),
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
    );
    final panel = Container(
      key: const Key('agenda_day_details'),
      // Recuos MEDIDOS na MASTER (topo do painel y209 → tinta do título y242 =
      // 33px; último card y617 → rodapé y646 = 29px), recozidos na
      // RECOMPOSIÇÃO para os três compromissos caberem junto de PRÓXIMOS
      // EVENTOS sem cortar nenhum.
      padding: const EdgeInsets.fromLTRB(
        _dayPanelPadding,
        22,
        _dayPanelPadding,
        22,
      ),
      decoration: AgendaProTokens.machineChassis(
        fill: AgendaProTokens.surface,
        radius: AgendaProTokens.radiusChassis,
        shadows: [
          ...AgendaProTokens.metalBezel(),
          ...AgendaProTokens.hardwareDepth(),
        ],
      ),
      child: body,
    );
    if (maxHeight == null) return panel;
    // Altura EXATA: é ela que dá à folha a régua completa do dia sem sobra.
    return SizedBox(height: maxHeight, child: panel);
  }

  /// Contagem do painel na forma da MASTER ("2 eventos", nunca "2 evento(s)").
  static String _eventCountLabel(int count) =>
      count == 1 ? '1 evento' : '$count eventos';

  /// Timbre da folha: "26 SET 2026" (dia + mês curto + ano) — a data do dia
  /// que está aberto, discreta, no cabeçalho da AGENDA DO DIA.
  static String _sheetDateLabel(DateTime day) {
    const months = [
      'JAN',
      'FEV',
      'MAR',
      'ABR',
      'MAI',
      'JUN',
      'JUL',
      'AGO',
      'SET',
      'OUT',
      'NOV',
      'DEZ',
    ];
    final d = day.day.toString().padLeft(2, '0');
    return '$d ${months[day.month - 1]} ${day.year}';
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

  /// Contagem do dia + painel AGENDA DO DIA + legenda.
  ///
  /// É a METADE SUPERIOR da coluna esquerda na composição wide e a seção de
  /// topo na composição empilhada — em ambos os casos é o instrumento
  /// protagonista da área principal (a MASTER: contagem acima, painel abaixo,
  /// legenda discreta no rodapé do bloco).
  Widget _buildDaySection(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> selectedItems,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _countLineHeight,
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: _chassisPadding),
              child: Text(
                selectedItems.isEmpty
                    ? 'Nenhum compromisso neste dia.'
                    : '${selectedItems.length} compromisso(s) neste dia',
                style: AgendaProTokens.typoDayCount,
              ),
            ),
          ),
        ),
        const SizedBox(height: _countToPanelGap),
        _buildDayDetails(merged, selectedItems),
        const SizedBox(height: _legendGap),
        SizedBox(height: _legendHeight, child: _buildLegend()),
      ],
    );
  }

  /// RECOMPOSIÇÃO (homologação visual) — COLUNA ESQUERDA:
  ///
  ///   AGENDA DO DIA      bloco PRINCIPAL: ocupa toda a altura que sobra depois
  ///                      do bloco secundário (≈65% ou mais da altura útil),
  ///                      com os cards respirando para preencher o painel
  ///   PRÓXIMOS EVENTOS   bloco SECUNDÁRIO: COMPACTO e com altura LIMITADA
  ///                      ([AgendaUpcomingEventsCard.heightFor]) — nunca cresce
  ///                      nem rouba altura da Agenda do Dia
  ///
  /// É este desenho que elimina a área preta que existia abaixo da Agenda do
  /// Dia (o que era vazio agora é o painel de PRÓXIMOS EVENTOS) sem deixar o
  /// bloco secundário dominar a coluna.
  ///
  /// Em janela BAIXA (o painel do dia não cabe inteiro no espaço que lhe
  /// resta), só ELE rola por dentro — Próximos Eventos nunca desaparece e
  /// nada estoura; em janela muito baixa, a coluna inteira rola.
  Widget _buildLeftColumn(
    List<AgendaOccupancy> merged,
    List<AgendaOccupancy> selectedItems,
    List<AgendaOccupancy> upcomingEvents, {
    required double availableHeight,
  }) {
    // Vãos medidos da MASTER: contagem (24) + vão 38 + painel + legenda
    // (14+22) + vão entre os dois painéis.
    const reserved =
        _countLineHeight +
        _countToPanelGap +
        _legendGap +
        _legendHeight +
        _sectionGap;
    final free = math.max(availableHeight - reserved, 0.0);

    // PRÓXIMOS EVENTOS — ALTURA LIMITADA: nunca passa dos três cards compactos
    // da MASTER, seja qual for o tamanho da janela. Toda a sobra vertical da
    // coluna pertence à Agenda do Dia (o bloco principal).
    final upcomingHeight = AgendaUpcomingEventsCard.heightFor(
      upcomingEvents.length,
    );
    // Piso do bloco principal: com a janela muito baixa os dois painéis não
    // cabem com seus mínimos — a coluna rola como um todo (nada é cortado).
    if (free < _minDayPanelHeight + upcomingHeight) {
      return SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: _countLineHeight,
              child: _dayCountLabel(selectedItems),
            ),
            const SizedBox(height: _countToPanelGap),
            _buildDayDetails(merged, selectedItems),
            const SizedBox(height: _legendGap),
            SizedBox(height: _legendHeight, child: _buildLegend()),
            const SizedBox(height: _sectionGap),
            AgendaUpcomingEventsCard(
              events: upcomingEvents,
              onTapEvent: _openOccupancy,
              onViewAll: () => _ctrl().setViewMode(AgendaViewMode.list),
            ),
          ],
        ),
      );
    }

    // A Agenda do Dia recebe TODO o restante (bloco principal): a folha
    // converte essa altura em régua horária, então não há mais vazio no rodapé
    // (a grade é estrutura, não sobra).
    final dayHeight = free - upcomingHeight;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: _countLineHeight,
          child: Align(
            alignment: Alignment.topLeft,
            child: _dayCountLabel(selectedItems),
          ),
        ),
        const SizedBox(height: _countToPanelGap),
        // BLOCO PRINCIPAL — ocupa toda a altura que sobrar.
        Expanded(
          child: _buildDayDetails(
            merged,
            selectedItems,
            maxHeight: dayHeight,
          ),
        ),
        const SizedBox(height: _legendGap),
        SizedBox(height: _legendHeight, child: _buildLegend()),
        const SizedBox(height: _sectionGap),
        // BLOCO SECUNDÁRIO — compacto e LIMITADO por construção.
        AgendaUpcomingEventsCard(
          events: upcomingEvents,
          onTapEvent: _openOccupancy,
          onViewAll: () => _ctrl().setViewMode(AgendaViewMode.list),
          limited: true,
        ),
      ],
    );
  }

  /// Contagem de compromissos do dia em foco — a linha acima do painel.
  Widget _dayCountLabel(List<AgendaOccupancy> selectedItems) {
    return Text(
      selectedItems.isEmpty
          ? 'Nenhum compromisso neste dia.'
          : '${selectedItems.length} compromisso(s) neste dia',
      style: AgendaProTokens.typoDayCount,
    );
  }

  /// Vão entre a Agenda do Dia (com legenda) e PRÓXIMOS EVENTOS.
  static const double _sectionGap = 10.0;

  /// Altura mínima do painel do dia — cabeçalho + o primeiro card inteiro.
  static const double _minDayPanelHeight = 268.0;

  /// Altura reservada para a contagem de compromissos do dia (MASTER: tinta de
  /// y158 a y179, corpo de 20px).
  static const double _countLineHeight = 20.0;

  /// Vão entre a contagem e o painel AGENDA DO DIA. Medido na MASTER: a tinta
  /// da contagem termina em y181 e o painel começa em y209. Na RECOMPOSIÇÃO o
  /// vão é recozido: a coluna esquerda abriga DOIS painéis (Agenda do Dia e
  /// Próximos Eventos) e o respiro excedente da referência é devolvido aos
  /// painéis — é o que permite os três cards do dia e os três próximos eventos
  /// caberem juntos, sem cortar nenhum compromisso.
  static const double _countToPanelGap = 18.0;

  /// Vão entre o painel e a legenda, e altura reservada para a legenda
  /// (MASTER: legenda de y660 a y695).
  static const double _legendGap = 10.0;
  static const double _legendHeight = 22.0;

  /// Recuo interno do painel usinado do dia. Medido na MASTER: o painel começa
  /// em x46 e os CARDS começam em x72 (barra de estado) — 26px dentro da fôrma.
  /// É este recuo que dá ao painel a densidade da referência (um painel largo
  /// com os cards ocupando quase toda a largura), NÃO os 38px do cabeçalho.
  static const double _dayPanelPadding = 26.0;

  /// Recuo do TEXTO do cabeçalho/contagem (MASTER: a data e a contagem de
  /// compromissos começam em x85 — 39px dentro da coluna, alinhadas com o
  /// conteúdo do painel do dia, não com a borda da fôrma).
  static const double _chassisPadding = 38.0;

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

  /// RECOMPOSIÇÃO (homologação visual) — COLUNA DIREITA:
  ///
  ///   CALENDÁRIO   protagonista: ocupa a MAIOR parte da coluna, com células
  ///                GRANDES (a altura da célula vem da sobra real, não de um
  ///                teto de mini-widget) e navegação de mês INTEGRADA ao visor;
  ///   PESQUISA     faixa COMPACTA ("Pergunte sobre sua agenda...") no rodapé:
  ///                uma linha, sem avatar nem conversa. Quando a resposta vem,
  ///                ela entra em até três linhas e a coluna rola, em vez de
  ///                cortar.
  ///
  /// O orçamento é derivado da ALTURA e da LARGURA reais da coluna: como a
  /// pesquisa é uma faixa de altura FIXA, o CALENDÁRIO absorve toda a sobra —
  /// a coluna nunca termina em vazio nem espreme o calendário.
  Widget _buildRightModule(
    List<AgendaOccupancy> occupancies, {
    required double availableHeight,
    required double availableWidth,
  }) {
    // ---------------------------------------------------------------------
    // ORÇAMENTO DA COLUNA DIREITA
    // ---------------------------------------------------------------------
    // Altura NATURAL da pesquisa rápida: a faixa compacta do rodapé (uma única
    // linha de campo). Não cresce com a coluna — o calendário é quem absorve.
    const quickAskHeight = AgendaQuickAskBar.barHeight;
    // 44px é o piso REAL da célula: número (disco) + pilotos + os respiros da
    // moldura não cabem em menos do que isso sem cortar conteúdo.
    const minCell = 44.0;
    // Vãos verticais entre as 6 linhas do grid (5 × 6px, medidos na MASTER).
    const gridGaps = 30.0;
    // Moldura do painel (8+8) + borda (1+1): o que o painel gasta FORA do
    // calendário interno (o orçamento vertical precisa somar os dois).
    const panelChrome = 18.0;

    // Trilha do grid derivada da LARGURA da coluna (a MESMA conta usada pelo
    // painel em [_calendarMetrics]).
    final metrics = _calendarMetrics(math.max(availableWidth - panelChrome, 0));
    // Teto da célula: pode crescer bastante (calendário GRANDE), mas mantém
    // proporção com a largura da coluna para não virar uma torre. O teto é
    // folgado o suficiente para o calendário ABSORVER o espaço que a antiga
    // faixa do DJ PRO AI ocupava, sem deixar vazio no rodapé da coluna.
    final maxCell = math.max(
      math.min(metrics.columnWidth * 1.6, 150.0),
      minCell,
    );

    // O calendário absorve TODO o espaço que sobra depois da faixa de pesquisa.
    final chrome = metrics.chrome + panelChrome;
    final calendarBudget = math.max(
      availableHeight - _moduleGap - quickAskHeight,
      minCell * 6 + gridGaps + chrome,
    );
    final cellHeight = ((calendarBudget - chrome - gridGaps) / 6).clamp(
      minCell,
      maxCell,
    );
    final calendarHeight = 6 * cellHeight + gridGaps + chrome;

    final calendar = _buildCalendarPanel(occupancies, cellHeight: cellHeight);
    // AJUSTE FINAL — a pesquisa rápida da Agenda: ponto de entrada curto para
    // consultas de leitura. O DJ PRO AI completo vive na tela própria.
    final quickAsk = AgendaQuickAskBar(
      clock: ref.read(agendaBlockClockProvider),
      // A frase sem data é respondida sobre o DIA EM FOCO (o que está na tela).
      fallbackDay: _effectiveSelectedDay(),
    );

    return KeyedSubtree(
      key: const Key('agenda_intelligent_section'),
      // Quando o conjunto (calendário + pesquisa com a resposta aberta) excede
      // a altura da coluna, ela ROLA como um todo: o crescimento da resposta
      // empurra o conteúdo em vez de cortá-lo.
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: availableHeight),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: calendarHeight, child: calendar),
              const SizedBox(height: _moduleGap),
              quickAsk,
            ],
          ),
        ),
      ),
    );
  }

  /// Vão entre os blocos da coluna direita (MASTER: 11px entre o calendário e
  /// o bloco seguinte).
  static const double _moduleGap = 11.0;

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
