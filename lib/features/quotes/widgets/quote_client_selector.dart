import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../clients/models/client.dart';
import '../../clients/providers/clients_provider.dart';
import '../../clients/utils/client_display_formatter.dart';
import '../utils/quote_client_search.dart';

/// Seletor de cliente no fluxo de montagem do orçamento.
///
/// Trabalha com os dados VIVOS de [clientsProvider]: mescla a lista base
/// recebida no construtor com o conteúdo vigente do provider, de modo que um
/// cliente recém-cadastrado (sem sair do orçamento) apareça imediatamente na
/// lista — mesmo padrão do seletor de itens do catálogo.
class QuoteClientSelectorSheet extends ConsumerStatefulWidget {
  const QuoteClientSelectorSheet({
    super.key,
    required this.clients,
    required this.selectedClientId,
    required this.pageContext,
  });

  final List<Client> clients;
  final String? selectedClientId;
  final BuildContext pageContext;

  @override
  ConsumerState<QuoteClientSelectorSheet> createState() =>
      _QuoteClientSelectorSheetState();
}

class _QuoteClientSelectorSheetState
    extends ConsumerState<QuoteClientSelectorSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Mescla a lista de base recebida no construtor com os clientes vigentes
  /// de [clientsProvider], de modo que um cliente recém-cadastrado (com id
  /// ausente em [widget.clients]) apareça imediatamente, sem substituir a base
  /// e sem duplicar.
  List<Client> get _clients {
    final base = widget.clients;
    final byId = {for (final client in base) client.id};
    return [
      ...base,
      for (final client in ref.watch(clientsProvider))
        if (!byId.contains(client.id)) client,
    ];
  }

  List<Client> get _filteredClients {
    return QuoteClientSearch.filter(_clients, _query);
  }

  /// Abre o cadastro de novo cliente por cima da modal, preservando a busca.
  /// Ao voltar com sucesso, localiza o cliente recém-criado em
  /// [clientsProvider] e o seleciona automaticamente (Fecha a modal devolvendo
  /// esse cliente para o orçamento).
  Future<void> _openNewClient() async {
    // Snapshot dos ids da BASE recebida no construtor ANTES do cadastro, para
    // reconhecer o cliente recém-criado após o retorno (mesmo padrão do
    // seletor de itens do catálogo).
    final knownBefore = <String>{
      for (final client in widget.clients) client.id,
    };

    final created = await widget.pageContext.push<bool>(AppRoutes.clientsNew);

    if (!mounted || created != true) {
      return;
    }

    // Relê o provider (já atualizado pelo novo cadastro) e procura o cliente
    // que ainda não existia na base antes — o recém-criado.
    final clientsAfter = ref.read(clientsProvider);
    final newlyCreated = clientsAfter
        .where((client) => !knownBefore.contains(client.id))
        .toList();

    if (newlyCreated.isEmpty) {
      return;
    }

    // Seleciona automaticamente o cliente recém-criado (em caso de mais de um
    // recém-criado improvável, prioriza o último).
    Navigator.of(context).pop(newlyCreated.last);
  }

  @override
  Widget build(BuildContext context) {
    final clients = _clients;
    final filtered = _filteredClients;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Selecionar cliente', style: AppTextStyles.titleMedium),
            const SizedBox(height: 16),
            AppTextField(
              key: const Key('quote_client_search_field'),
              label: 'Buscar cliente',
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 12),
            // Ação permanente: cadastrar um novo cliente sem sair do orçamento,
            // mesmo quando já existem clientes cadastrados ou a busca está vazia.
            OutlinedButton.icon(
              key: const Key('quote_new_client_button'),
              onPressed: _openNewClient,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Novo cliente'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
            const SizedBox(height: 16),
            if (clients.isEmpty) ...[
              Text(
                'Nenhum cliente cadastrado. Cadastre um cliente para '
                'continuar o orçamento.',
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                key: const Key('quote_register_client_button'),
                label: 'Cadastrar cliente',
                onPressed: _openNewClient,
              ),
            ] else if (filtered.isEmpty) ...[
              Text(
                'Nenhum cliente encontrado para a busca.',
                style: AppTextStyles.bodyMedium,
              ),
            ] else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: filtered.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final client = filtered[index];
                    final isSelected = client.id == widget.selectedClientId;
                    final tradeName = client.tradeName?.trim();
                    final hasTradeName =
                        tradeName != null && tradeName.isNotEmpty;
                    final primaryName = hasTradeName ? tradeName : client.name;

                    return Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('quote_client_option_${client.id}'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop(client),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.1)
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      primaryName,
                                      style: AppTextStyles.titleSmall,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    client.type.label,
                                    style: AppTextStyles.caption.copyWith(
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                              if (hasTradeName) ...[
                                const SizedBox(height: 4),
                                Text(
                                  client.name,
                                  style: AppTextStyles.bodyMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              if (ClientDisplayFormatter.formatPrimaryContact(
                                    client,
                                  ) !=
                                  null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  ClientDisplayFormatter.formatPrimaryContact(
                                    client,
                                  )!,
                                  style: AppTextStyles.bodyMedium,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<Client?> showQuoteClientSelector({
  required BuildContext context,
  required List<Client> clients,
  required String? selectedClientId,
}) {
  return showModalBottomSheet<Client>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return QuoteClientSelectorSheet(
        clients: clients,
        selectedClientId: selectedClientId,
        pageContext: context,
      );
    },
  );
}
