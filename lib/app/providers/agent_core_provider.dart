import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/core/lookup/providers/http_client_provider.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_image_generation_port.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/generate_image_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/weather_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
import 'package:eventpro/features/agenda/providers/agenda_weather_provider.dart';
import 'package:eventpro/features/agenda/services/weather/open_meteo_daily_forecast.dart';
import 'package:eventpro/features/catalog/providers/catalog_repository_provider.dart';
import 'package:eventpro/features/clients/assistant/client_write_adapter.dart';
import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/clients/providers/clients_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/equipment/assistant/equipment_write_adapter.dart';
import 'package:eventpro/features/equipment/providers/equipment_availability_service_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_service_provider.dart';
import 'package:eventpro/features/equipment/providers/quote_equipment_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/quote_vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_repository_provider.dart';
import 'package:eventpro/features/operations/providers/operational_lot_repository_provider.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/providers/quote_clock_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_company_logo_storage_provider.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:eventpro/features/settings/providers/company_profile_repository_provider.dart';
// IMG-1 — o adapter de geração de imagem (OpenAI via backend seguro) vive no
// módulo de imagem; o Agent Core só consome a porta abstrata.
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';

import 'play_agenda_action_provider.dart';
import 'play_module_query_provider.dart';

/// FASE 1 — production capabilities for the Agent Core.
///
/// Same switch set the PLAY route already uses for CAMADA 2: the agent may read
/// and may create Agenda events (with confirmation). Reads are gated by the
/// catalogue capabilities, so a module that is off is not offered to the model.
///
/// FASE 3 — the operational writes (client create/update, inventory update) are
/// turned on here, one switch per operation. Turning a switch off removes the
/// tool from the catalogue AND its handler from the executor, so no call can
/// reach a write path that was disabled.
AssistantCapabilities get agentCoreCapabilities =>
    AssistantCapabilities.localPlayUi().copyWith(
      canPlayModelContext: true,
      canPlayDiagnosticSurfaces: false,
      canExecuteCreateEvent: true,
      canExecuteCreateClient: true,
      canExecuteUpdateClient: true,
      canExecuteUpdateEquipment: true,
      // FASE 3 — escrita do orçamento (rascunho), habilitada de forma cirúrgica:
      // é o fluxo necessário para o trabalho real. A execução continua passando
      // pelo Write Guard (confirmação explícita) e pela leitura de volta.
      canExecuteCreateQuote: true,
      // IMG-1 — geração de imagem no chat. Habilita a ferramenta no catálogo e
      // o handler no executor. O gasto continua bloqueado pela autorização de
      // custo (`IMAGE_PAID_GENERATION`) e, de forma autoritativa, pelo gate do
      // backend: ligar este switch não faz nenhuma cobrança por si só.
      canExecuteGenerateImage: true,
    );

/// IMG-1 — caixa de entrada de turno das imagens geradas.
///
/// Instância **única** compartilhada entre o handler `generate_image` (que
/// deposita) e o pipeline da conversa (que retira, anexando a imagem à
/// mensagem). Providers distintos recriariam caixas distintas e a imagem nunca
/// chegaria ao chat.
final playGeneratedImageInboxProvider = Provider<PlayGeneratedImageInbox>((
  ref,
) {
  return PlayGeneratedImageInbox();
});

/// IMG-1 — porta de geração de imagem entregue ao Agent Core.
final playImageGenerationPortProvider = Provider<PlayImageGenerationPort>((ref) {
  return ref.watch(playImageGenerationPortAdapterProvider);
});

/// FASE 1 — the Agent Core tool set, from the single catalogue.
final agentCoreToolsProvider = Provider<List<AgentTool>>((ref) {
  return const AgentToolRegistry().enabled(capabilities: agentCoreCapabilities);
});

/// FASE 1 — real tool executor: one handler per catalogue wire name.
final agentCoreExecutorProvider = Provider<AgentToolExecutor>((ref) {
  final agendaTools = ref.watch(playAgendaToolsProvider);
  final modulePort = ref.watch(playModuleQueryPortProvider);
  final capabilities = agentCoreCapabilities;

  // FASE 3 — the write handlers are registered only when their capability is
  // on. A disabled write therefore has no handler at all: the call can never
  // reach a write path, and the Write Guard has nothing to gate.
  final writeHandlers = <AgentToolHandler>[
    if (capabilities.canExecuteCreateClient)
      ModuleWriteAgentTool(
        ClientCreateWritePort(
          create: (draft) =>
              ref.read(clientsProvider.notifier).createClient(draft),
          readById: (id) => ref.read(clientRepositoryProvider).findById(id),
        ),
      ),
    if (capabilities.canExecuteUpdateClient)
      ModuleWriteAgentTool(
        ClientUpdateWritePort(
          readAll: () => ref.read(clientRepositoryProvider).listAll(),
          update: (client) async {
            try {
              await ref.read(clientRepositoryProvider).update(client);
              ref
                  .read(clientsProvider.notifier)
                  .hydrate(await ref.read(clientRepositoryProvider).listAll());
              return true;
            } catch (_) {
              return false;
            }
          },
          readById: (id) => ref.read(clientRepositoryProvider).findById(id),
        ),
      ),
    if (capabilities.canExecuteUpdateEquipment)
      ModuleWriteAgentTool(
        EquipmentUpdateWritePort(
          readAll: () => ref.read(equipmentRepositoryProvider).listAll(),
          readById: (id) => ref.read(equipmentRepositoryProvider).findById(id),
          update: (equipment) async {
            final result = await ref
                .read(equipmentServiceProvider)
                .update(equipment);
            if (result.isSuccess) {
              ref.invalidate(equipmentProvider);
            }
            return result;
          },
        ),
      ),
    // FASE 3 — escrita do orçamento (rascunho) para o Agent Core.
    //
    // Persistência pela MESMA porta da tela de Orçamentos
    // (`QuotesNotifier.addQuote` → `QuoteDraftCreationService`), e o emissor é
    // congelado antes de gravar pela mesma captura da tela de "Novo orçamento".
    // A leitura de volta é feita no repositório (persistência real), nunca na
    // memória — só um registro confirmado pode virar sucesso.
    if (capabilities.canExecuteCreateQuote)
      ModuleWriteAgentTool(
        QuoteCreateWritePort(
          createDraft: (draft) async {
            final notifier = ref.read(quotesProvider.notifier);
            final alreadyKnown = notifier.findById(draft.id) != null;
            final ok = await notifier.addQuote(draft);
            if (!ok) {
              return QuoteDraftCreationOutcome.failure(
                'não foi possível gravar o orçamento',
              );
            }
            final persisted = await ref
                .read(quoteRepositoryProvider)
                .findById(draft.id);
            if (persisted == null) {
              return QuoteDraftCreationOutcome.failure(
                'não foi possível confirmar a gravação do orçamento',
              );
            }
            return alreadyKnown
                ? QuoteDraftCreationOutcome.idempotent(persisted)
                : QuoteDraftCreationOutcome.created(persisted);
          },
          readById: (id) => ref.read(quoteRepositoryProvider).findById(id),
          // Resolve uma proposta repetida ao rascunho que já a representa —
          // inclusive quando o id dele veio de uma geração anterior, cuja
          // derivação não é reproduzível hoje (nenhum rascunho real é
          // duplicado por causa de mudança de algoritmo de id).
          listAll: () => ref.read(quoteRepositoryProvider).listAll(),
          // O catálogo REAL é quem decide se um `catalogItemId` existe. Sem
          // esta porta a escrita aceitaria qualquer id que o modelo dissesse —
          // e um vínculo inventado é indistinguível de um vínculo válido para
          // quem abre o orçamento depois.
          findCatalogItem: (id) =>
              ref.read(catalogRepositoryProvider).findById(id),
          // Vincula o rascunho ao cadastro do cliente quando o nome identifica
          // um único cliente. Sem isso o orçamento nasce sem `sourceClientId` e
          // a tela de edição não consegue salvá-lo.
          listClients: () => ref.read(clientRepositoryProvider).listAll(),
          companySnapshotPort: QuoteAssistantCompanySnapshotResolver(
            profiles: ref.read(companyProfileRepositoryProvider),
            coordinator: QuoteNewDraftCompanySnapshotCoordinator(
              logoStorage: ref.read(quoteCompanyLogoStorageProvider),
            ),
          ),
          clock: ref.read(quoteClockProvider),
        ),
      ),
    // IMG-1 — geração de imagem. Registrado apenas quando a capability está
    // ligada: desligada, não existe handler e a chamada do modelo morre em
    // `tool_not_available`, nunca num gasto inesperado.
    if (capabilities.canExecuteGenerateImage)
      GenerateImageAgentTool(
        port: ref.watch(playImageGenerationPortProvider),
        inbox: ref.watch(playGeneratedImageInboxProvider),
      ),
  ];

  return AgentToolRouter([
    ...writeHandlers,
    QueryAgendaAgentTool(agendaTools),
    CheckAvailabilityAgentTool(agendaTools),
    CreateEventAgentTool(ref.watch(playAgendaActionPortProvider)),
    ModuleReadAgentTool(
      name: 'search_quotes',
      module: PlayModule.quote,
      port: modulePort,
      // The quote read adapter keys the client filter as `clientDisplayName`;
      // the tool accepts the catalogue's `clientNameContains` spelling.
      nameFilterField: 'clientDisplayName',
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'get_quote',
      module: PlayModule.quote,
      port: modulePort,
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'search_client',
      module: PlayModule.client,
      port: modulePort,
      nameFilterField: 'name',
    ),
    ModuleReadAgentTool(
      name: 'query_inventory',
      module: PlayModule.equipment,
      port: modulePort,
      nameFilterField: 'name',
    ),
    // OMO-1 — catálogo comercial com preço unitário (somente leitura).
    ModuleReadAgentTool(
      name: 'search_catalog',
      module: PlayModule.catalog,
      port: modulePort,
      nameFilterField: 'name',
    ),
    ModuleReadAgentTool(
      name: 'search_contracts',
      module: PlayModule.contract,
      port: modulePort,
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'get_contract',
      module: PlayModule.contract,
      port: modulePort,
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'search_lots',
      module: PlayModule.operationalLot,
      port: modulePort,
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'get_lot',
      module: PlayModule.operationalLot,
      port: modulePort,
      numberFilterField: 'number',
    ),
    ModuleReadAgentTool(
      name: 'search_vehicles',
      module: PlayModule.vehicle,
      port: modulePort,
      nameFilterField: 'plate',
    ),
    ModuleReadAgentTool(
      name: 'get_vehicle',
      module: PlayModule.vehicle,
      port: modulePort,
      numberFilterField: 'plate',
    ),
    // CLIMA — informação externa com fonte real (Open-Meteo), no MESMO local que
    // a Agenda já usa. Nenhum local é inventado: sem cidade/permissão, a
    // ferramenta falha e o assistente admite que não conseguiu ver.
    WeatherAgentTool(
      service: OpenMeteoDailyForecastService(),
      resolvePlace: () async {
        final resolution = await ref.read(agendaWeatherLocationProvider.future);
        return resolution.place;
      },
    ),
    // FASE 2 — missão multi-tool: orçamento → estoque/contrato. Todos leem
    // serviços reais; nenhum altera o ERP.
    FindQuoteAgentTool(ref.watch(quoteRepositoryProvider)),
    ListQuoteEquipmentAgentTool(
      ref.watch(quoteRepositoryProvider),
      ref.watch(quoteEquipmentRepositoryProvider),
      ref.watch(equipmentRepositoryProvider),
    ),
    CheckEquipmentAvailabilityAgentTool(
      ref.watch(equipmentAvailabilityServiceProvider),
      ref.watch(equipmentRepositoryProvider),
    ),
    ContractForQuoteAgentTool(
      ref.watch(quoteRepositoryProvider),
      ref.watch(contractRepositoryProvider),
    ),
    // FASE 4B — missão: operações e logística verificáveis (evento → lote →
    // veículos). Somente LEITURA; nenhuma cria, altera ou fecha lote/veículo.
    ListEventLotsAgentTool(
      ref.watch(quoteRepositoryProvider),
      ref.watch(operationalLotRepositoryProvider),
    ),
    ListEventVehiclesAgentTool(
      ref.watch(quoteRepositoryProvider),
      ref.watch(quoteVehicleRepositoryProvider),
      ref.watch(vehicleRepositoryProvider),
    ),
  ]);
});

/// FASE 1 — the reasoner. Native tool calling when the secure backend is
/// configured; the deterministic structural reasoner otherwise, so the app (and
/// the deterministic tests) stay fully functional offline.
final agentCoreReasonerProvider = Provider<AgentReasoner>((ref) {
  final endpoint = _deepSeekEndpointUrl.trim();
  if (endpoint.isEmpty) {
    return DeterministicAgentReasoner();
  }
  return DeepSeekAgentReasoner(
    client: ref.watch(httpClientProvider),
    secretProvider: const LocalAssistantSecretProvider(),
    endpointUrl: endpoint,
  );
});

/// FASE 1 — the reasoning loop.
///
/// FASE 4C — the surface capabilities are handed to the loop so every read tool
/// can pass them to the module query port; without them the structured reads
/// would be refused by their own capability gate.
final agentCoreEngineProvider = Provider<AgentCoreEngine>((ref) {
  return AgentCoreEngine(
    reasoner: ref.watch(agentCoreReasonerProvider),
    executor: ref.watch(agentCoreExecutorProvider),
    tools: ref.watch(agentCoreToolsProvider),
    capabilities: agentCoreCapabilities,
    // FASE 4B — the read-only investigation now covers operations and
    // logistics too (Agenda → Orçamento → Contrato → Estoque → Lote →
    // Veículos), so the step budget is raised to fit the richer mission. It
    // stays a hard safety bound: the loop always terminates.
    policy: const AgentPolicy(maxSteps: 12),
  );
});

/// FASE 2.1 — operational routing policy, fed by the **single** catalogue: the
/// tool→module map is derived from `PlayToolRegistry.tools`, so a tool that is
/// renamed in the catalogue can never silently drift from the router.
final agentCoreRoutingProvider = Provider<AgentCoreRoutingPolicy>((ref) {
  final modules = <String, String>{
    for (final tool in PlayToolRegistry.tools) tool.wireName: tool.module.name,
  };
  return AgentCoreRoutingPolicy(toolModules: modules);
});

/// FASE 2.5 — the surface-neutral brain gateway. Any surface (PLAY today,
/// WhatsApp later) opens its conversation from here, so every surface talks to
/// the ONE brain instead of re-implementing intelligence.
final agentCoreGatewayProvider = Provider<AgentCoreGateway>((ref) {
  return AgentCoreGateway(
    engine: ref.watch(agentCoreEngineProvider),
    scope: AgentCoreReplyScope.routed,
    routing: ref.watch(agentCoreRoutingProvider),
  );
});

/// FASE 2.5 — the PLAY conversation, opened from the shared gateway. `routed`
/// hands every operational turn to the brain: a write, a confirmation and any
/// turn answered with a tool call (a single read included). Only a turn with no
/// tool call — pure conversation — keeps the legacy fallback.
final agentCoreBridgeProvider = Provider<AgentCoreConversation>((ref) {
  return ref.watch(agentCoreGatewayProvider).open('play');
});

/// Same compile-time switch used by the model provider layer.
const String _deepSeekEndpointUrl = String.fromEnvironment('DJPROAI_ENDPOINT');
