import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/core/lookup/providers/http_client_provider.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agenda_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/deterministic_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/erp_module_agent_tools.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_read_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/assistant/services/local_assistant_secret_provider.dart';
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
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';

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
    );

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
