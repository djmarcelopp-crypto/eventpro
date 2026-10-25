import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/agenda/assistant/agenda_assistant_read_adapter.dart';
import 'package:eventpro/features/agenda/assistant/local_agenda_tools.dart';
import 'package:eventpro/features/agenda/providers/agenda_block_repository_provider.dart';
import 'package:eventpro/features/agenda/utils/agenda_query_service.dart';
import 'package:eventpro/features/assistant/domain/play_agenda_tools/play_agenda_tools.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/models/assistant_read_query.dart';
import 'package:eventpro/features/assistant/services/agenda_tools_query_port.dart';
import 'package:eventpro/features/assistant/services/local_play_module_query_service.dart';
import 'package:eventpro/features/assistant/services/local_assistant_read_gateway.dart';
import 'package:eventpro/features/catalog/assistant/catalog_assistant_read_adapter.dart';
import 'package:eventpro/features/catalog/providers/catalog_repository_provider.dart';
import 'package:eventpro/features/clients/assistant/client_assistant_read_adapter.dart';
import 'package:eventpro/features/clients/providers/client_repository_provider.dart';
import 'package:eventpro/features/clients/utils/client_query_service.dart';
import 'package:eventpro/features/contracts/assistant/contract_assistant_read_adapter.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:eventpro/features/equipment/assistant/equipment_assistant_read_adapter.dart';
import 'package:eventpro/features/equipment/providers/equipment_availability_service_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_category_repository_provider.dart';
import 'package:eventpro/features/equipment/providers/equipment_repository_provider.dart';
import 'package:eventpro/features/equipment/utils/equipment_query_service.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_read_adapter.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_query_service.dart';
import 'package:eventpro/features/logistics/assistant/vehicle_assistant_read_adapter.dart';
import 'package:eventpro/features/logistics/providers/vehicle_repository_provider.dart';
import 'package:eventpro/features/logistics/providers/vehicle_type_repository_provider.dart';
import 'package:eventpro/features/logistics/utils/vehicle_query_service.dart';
import 'package:eventpro/features/operations/assistant/operational_lot_assistant_read_adapter.dart';
import 'package:eventpro/features/operations/providers/operational_lot_repository_provider.dart';
import 'package:eventpro/features/operations/utils/operational_lot_query_service.dart';

/// App composition root for PLAY multi-module structured reads.
///
/// Knows assistant contracts, per-module adapters and Drift repositories.
/// PLAY widgets receive only [PlayModuleQueryPort] via constructor injection.
final playModuleQueryPortProvider = Provider<PlayModuleQueryPort>((ref) {
  final agendaQueryService = AgendaQueryService(
    ref.watch(agendaBlockRepositoryProvider),
    ref.watch(quoteRepositoryProvider),
  );
  final gateway = LocalAssistantReadGateway(
    quoteAdapter: QuoteAssistantReadAdapter(
      QuoteQueryService(ref.watch(quoteRepositoryProvider)),
    ),
    additionalAdapters: {
      AssistantReadModules.client: ClientAssistantReadAdapter(
        ClientQueryService(ref.watch(clientRepositoryProvider)),
      ),
      AssistantReadModules.agenda: AgendaAssistantReadAdapter(
        agendaQueryService,
      ),
      // C5.11 — read-only Estoque/Equipamentos structured reads. Only
      // allowlisted attributes reach the assistant stack; availability is the
      // dynamic snapshot (peak quote demand vs stock), never persisted.
      AssistantReadModules.equipment: EquipmentAssistantReadAdapter(
        EquipmentQueryService(
          equipmentRepository: ref.watch(equipmentRepositoryProvider),
          categoryRepository: ref.watch(equipmentCategoryRepositoryProvider),
          availabilityService: ref.watch(equipmentAvailabilityServiceProvider),
        ),
      ),
      // OMO-1 — Catálogo comercial (itens e pacotes) com preço unitário.
      // Read-only: é a única fonte de preço do ERP, por isso o agente a usa
      // antes de montar orçamento. Nenhum adapter de escrita existe aqui.
      AssistantReadModules.catalog: CatalogAssistantReadAdapter(
        ref.watch(catalogRepositoryProvider),
      ),
      // CP-4 — read-only Contratos. The originating quote is surfaced to the
      // assistant by its public number; the internal quoteId never leaves the
      // adapter. No write adapter exists for contracts, by design.
      AssistantReadModules.contract: ContractAssistantReadAdapter(
        ContractQueryService(ref.watch(contractRepositoryProvider)),
        quoteNumberResolver: (quoteId) async {
          final quote = await ref
              .watch(quoteRepositoryProvider)
              .findById(quoteId);
          return quote?.number;
        },
      ),
      // CP-5 — read-only Operações (lotes). The originating quote is not
      // exposed: it is used as an internal filter only. No write adapter
      // exists for lots, by design.
      AssistantReadModules.operationalLot: OperationalLotAssistantReadAdapter(
        OperationalLotQueryService(ref.watch(operationalLotRepositoryProvider)),
      ),
      // CP-5 — read-only Logística (frota). Vehicle-type names are resolved for
      // display; the raw vehicleTypeId never leaves the adapter. No write
      // adapter exists for vehicles, by design.
      AssistantReadModules.vehicle: VehicleAssistantReadAdapter(
        VehicleQueryService(
          vehicleRepository: ref.watch(vehicleRepositoryProvider),
          typeRepository: ref.watch(vehicleTypeRepositoryProvider),
        ),
      ),
    },
  );
  // FEATURE-025 — agenda reads are served by the DJ PRO AI tools, which read
  // the same real services. Every other module keeps its adapter path.
  return AgendaToolsQueryPort(
    LocalPlayModuleQueryService(gateway: gateway),
    agendaTools: ref.watch(playAgendaToolsProvider),
  );
});

/// FEATURE-025 — the DJ PRO AI agenda tool surface (read-only).
///
/// Exposed separately from the module query port so the PLAY pipeline can ask
/// the agenda something the current result page cannot answer (e.g. "o que vem
/// depois desse evento?").
final playAgendaToolsProvider = Provider<PlayAgendaToolPort>((ref) {
  return LocalAgendaTools(
    AgendaQueryService(
      ref.watch(agendaBlockRepositoryProvider),
      ref.watch(quoteRepositoryProvider),
    ),
  );
});
