import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/module_reader/module_reader.dart';
import 'client_list_feedback.dart';
import 'client_type.dart';
import 'models/client.dart';
import 'providers/client_list_controller.dart';
import 'providers/clients_provider.dart';
import 'utils/client_city_state_formatter.dart';
import 'utils/client_count_formatter.dart';
import 'widgets/client_avatar.dart';
import 'widgets/client_list_item.dart';
import 'widgets/client_reader_panel.dart';
import 'widgets/client_search_field.dart';
import 'widgets/client_section_header.dart';
import 'widgets/client_sort_selector.dart';
import 'widgets/client_type_filter_bar.dart';
import 'widgets/clients_empty_state.dart';
import 'widgets/clients_page_header.dart';
import 'widgets/clients_pagination_bar.dart';

class ClientsScreen extends ConsumerStatefulWidget {
  const ClientsScreen({super.key});

  @override
  ConsumerState<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends ConsumerState<ClientsScreen> {
  final _searchController = TextEditingController();
  final _allClientsSectionKey = GlobalKey();

  /// PADRÃO DE NAVEGAÇÃO DOS MÓDULOS — item em leitura ampliada (paisagem).
  /// Em retrato continua nulo: o toque abre a ficha completa.
  String? _readerClientId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openNewClient() async {
    final created = await context.push<bool>(AppRoutes.clientsNew);

    if (created == true && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ClientListFeedbackPresenter.showSnackBar(ClientListFeedback.created);
        }
      });
    }
  }

  void _openClientDetail(String clientId) {
    // Paisagem: o toque revela o painel ampliado ao lado da lista. Retrato:
    // segue para a ficha completa, como sempre.
    if (ModuleReaderLayout.isWide(context)) {
      setState(() => _readerClientId = clientId);
      return;
    }
    context.push(AppRoutes.clientsDetail(clientId));
  }

  void _scrollToAllClients() {
    final sectionContext = _allClientsSectionKey.currentContext;
    if (sectionContext == null) {
      return;
    }
    Scrollable.ensureVisible(
      sectionContext,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      alignment: 0.0,
    );
  }

  void _setQuery(String value) {
    ref.read(clientListControllerProvider.notifier).setQuery(value);
  }

  @override
  Widget build(BuildContext context) {
    final clients = ref.watch(clientsProvider);
    final state = ref.watch(clientListControllerProvider);
    final view = computeClientListView(clients: clients, state: state);

    final filtered = view.pageItems;
    final totalFiltered = view.totalFiltered;
    final totalPages = view.totalPages;
    final recentClients = view.recent;
    final birthdayClients = view.birthday;
    final showHighlights = view.showHighlights;
    final now = DateTime.now();

    String? selectedClientId;
    for (final client in clients) {
      if (client.id == _readerClientId) {
        selectedClientId = client.id;
        break;
      }
    }
    Client? selectedClient;
    for (final client in clients) {
      if (client.id == selectedClientId) {
        selectedClient = client;
        break;
      }
    }

    return Scaffold(
      // Preto cheio, como o fundo aprovado da Home mobile.
      backgroundColor: Colors.black,
      appBar: ClientsPageHeader(
        title: 'Clientes',
        showNewClientButton: clients.isNotEmpty,
        onNewClient: _openNewClient,
      ),
      body: clients.isEmpty
          ? ClientsEmptyState(onNewClient: _openNewClient)
          : ModuleReaderLayout(
              list: ListView(
              key: const Key('clients_scroll'),
              // 40 no fim: respiro para o último bloco não encostar no rodapé
              // do shell (a barra inferior já é desenhada por fora da lista).
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 40),
              children: [
                ClientSearchField(
                  controller: _searchController,
                  onChanged: _setQuery,
                ),
                const SizedBox(height: 14),
                // Filtros e ordenação: em telas de iPhone o seletor de ordem
                // desce para a própria linha. Dividir a linha entre chips e
                // seletor apertava os rótulos ("Pessoa Fí…").
                LayoutBuilder(
                  builder: (context, constraints) {
                    final filters = ClientTypeFilterBar(
                      selected: state.typeFilter,
                      onChanged: (value) => ref
                          .read(clientListControllerProvider.notifier)
                          .setTypeFilter(value),
                    );
                    final sort = ClientSortSelector(
                      selected: state.sort,
                      onChanged: (value) => ref
                          .read(clientListControllerProvider.notifier)
                          .setSort(value),
                    );
                    if (constraints.maxWidth < 520) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          filters,
                          const SizedBox(height: 12),
                          sort,
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: filters),
                        const SizedBox(width: 12),
                        sort,
                      ],
                    );
                  },
                ),
                // Os dois painéis de destaque ficam lado a lado apenas quando
                // há largura para o título de cada um caber em uma linha. No
                // iPhone eles se empilham: antes, em ~140 de conteúdo, o
                // título quebrava letra por letra.
                if (showHighlights) ...[
                  const SizedBox(height: 28),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final panels = <Widget>[
                        _HighlightPanel(
                          title: 'Últimos cadastrados',
                          emptyMessage: 'Nenhum cadastro recente',
                          onSeeAll: _scrollToAllClients,
                          children: [
                            for (final client in recentClients)
                              _RecentClientTile(
                                key: Key('recent_client_${client.id}'),
                                client: client,
                                now: now,
                                onTap: () => _openClientDetail(client.id),
                              ),
                          ],
                        ),
                        _HighlightPanel(
                          title: 'Aniversariantes do mês',
                          emptyMessage: 'Nenhum aniversariante neste mês',
                          horizontal: true,
                          onSeeAll: _scrollToAllClients,
                          children: [
                            for (final client in birthdayClients)
                              _BirthdayClientTile(
                                key: Key('birthday_client_${client.id}'),
                                client: client,
                                now: now,
                                onTap: () => _openClientDetail(client.id),
                              ),
                          ],
                        ),
                      ];
                      if (constraints.maxWidth < 640) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            panels.first,
                            const SizedBox(height: 16),
                            panels.last,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: panels.first),
                          const SizedBox(width: 24),
                          Expanded(child: panels.last),
                        ],
                      );
                    },
                  ),
                ],
                const SizedBox(height: 32),
                Column(
                  key: _allClientsSectionKey,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClientSectionHeader(
                      title: 'Todos os clientes',
                      trailing: Text(
                        state.hasActiveFilters
                            ? '${ClientCountFormatter.format(totalFiltered)} resultado${totalFiltered == 1 ? '' : 's'}'
                            : ClientCountFormatter.format(totalFiltered),
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      const _NoResults()
                    else
                      for (final client in filtered)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: ClientListItem(
                            key: Key('client_list_item_${client.id}'),
                            client: client,
                            onTap: () => _openClientDetail(client.id),
                          ),
                        ),
                    const SizedBox(height: 8),
                    ClientsPaginationBar(
                      page: state.page,
                      pageSize: ClientListUiState.pageSize,
                      totalItems: totalFiltered,
                      totalPages: totalPages,
                      onPrevious: () => ref
                          .read(clientListControllerProvider.notifier)
                          .previousPage(),
                      onNext: () => ref
                          .read(clientListControllerProvider.notifier)
                          .nextPage(),
                    ),
                  ],
                ),
              ],
            ),
              detail: selectedClient == null
                  ? null
                  : ClientReaderPanel(
                      client: selectedClient,
                      onOpenDetail: () => context.push(
                        AppRoutes.clientsDetail(selectedClient!.id),
                      ),
                    ),
              placeholder: const ModuleReaderPlaceholder(
                message: 'Ficha ampliada do cliente',
              ),
            ),
    );
  }
}

/// Shared container for the highlight sections ("ÚLTIMOS CADASTRADOS" and
/// "ANIVERSARIANTES DO MÊS"). Always rendered, with an empty state when there
/// is no data, so the reference composition is preserved.
class _HighlightPanel extends StatelessWidget {
  const _HighlightPanel({
    required this.title,
    required this.emptyMessage,
    required this.onSeeAll,
    required this.children,
    this.horizontal = false,
  });

  final String title;
  final String emptyMessage;
  final VoidCallback onSeeAll;
  final List<Widget> children;

  /// When true the children are laid out in a wrapping horizontal row
  /// (used by "ANIVERSARIANTES DO MÊS", mirroring the reference).
  final bool horizontal;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClientSectionHeader(
            title: title,
            trailing: TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                foregroundColor: AppColors.primary,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ver todos',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  SizedBox(width: 2),
                  Icon(Icons.arrow_forward, size: 14),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (children.isEmpty)
            _EmptyHighlight(message: emptyMessage)
          else if (horizontal)
            Wrap(spacing: 20, runSpacing: 10, children: children)
          else
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: child),
        ],
      ),
    );
  }
}

/// Compact row used by "ÚLTIMOS CADASTRADOS": avatar, name, "PF • Cidade/UF"
/// and a "Hoje"/"Ontem" badge, mirroring the approved reference.
class _RecentClientTile extends StatelessWidget {
  const _RecentClientTile({
    super.key,
    required this.client,
    required this.onTap,
    required this.now,
  });

  final Client client;
  final VoidCallback onTap;
  final DateTime now;

  String? get _relativeDay {
    final today = DateTime(now.year, now.month, now.day);
    final created = DateTime(
      client.createdAt.year,
      client.createdAt.month,
      client.createdAt.day,
    );
    final diff = today.difference(created).inDays;
    if (diff <= 0) {
      return 'Hoje';
    }
    if (diff == 1) {
      return 'Ontem';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final typeAbbrev = client.type == ClientType.individual ? 'PF' : 'PJ';
    final cityState = ClientCityStateFormatter.format(client);
    final meta = cityState == null ? typeAbbrev : '$typeAbbrev • $cityState';
    final badge = _relativeDay;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              ClientAvatar(client: client, radius: 16),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      client.name,
                      // Duas linhas: "Mariana Albuquerque de Vasconcelos" e
                      // "Buffet Estrela do Sul Eventos e Cerimônias Ltda" não
                      // podem sair como "Mariana Albuquerque de Vascon…". O
                      // público 45+ precisa ler o nome inteiro.
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleSmall.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    badge,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact row used by "ANIVERSARIANTES DO MÊS": bullet, name and the
/// "dd/mm" date, mirroring the approved reference. When the birthday matches
/// today's day and month (year ignored), a subtle "Hoje" badge is shown.
class _BirthdayClientTile extends StatelessWidget {
  const _BirthdayClientTile({
    super.key,
    required this.client,
    required this.now,
    required this.onTap,
  });

  final Client client;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final birthday = client.birthday;
    final dayMonth = birthday == null
        ? null
        : '${birthday.day.toString().padLeft(2, '0')}/'
              '${birthday.month.toString().padLeft(2, '0')}';
    final isToday = isBirthdayToday(birthday, now);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '•',
                style: TextStyle(
                  color: AppColors.primary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  client.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.titleSmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (dayMonth != null) ...[
                const SizedBox(width: 8),
                Text('•', style: TextStyle(color: AppColors.secondaryText)),
                const SizedBox(width: 6),
                Text(
                  dayMonth,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.secondaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (isToday) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    'Hoje',
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyHighlight extends StatelessWidget {
  const _EmptyHighlight({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: AppTextStyles.caption.copyWith(color: AppColors.secondaryText),
        ),
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  const _NoResults();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.search_off,
            size: 32,
            color: AppColors.secondaryText,
          ),
          const SizedBox(height: 8),
          Text('Nenhum cliente encontrado', style: AppTextStyles.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Ajuste a busca ou os filtros para ver mais resultados.',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
