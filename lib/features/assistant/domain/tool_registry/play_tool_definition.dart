import '../../services/assistant_capabilities.dart';
import '../play_module_query/play_module.dart';

/// Whether a tool only observes the ERP or changes it.
///
/// Mirrors the product rule: reads may run directly, writes must be prepared
/// and confirmed before execution.
enum PlayToolKind {
  read,
  write;

  bool get isWrite => this == PlayToolKind.write;
}

/// Capability that gates a tool.
///
/// The registry names the capability instead of holding the boolean, so the
/// catalogue stays a plain serializable value and there is one single place
/// that knows which switch turns each tool on. Adding a module later means
/// adding a value here — never editing the catalogue's phrasing.
enum PlayToolCapability {
  structuredAgendaRead,
  structuredQuoteRead,
  structuredClientRead,
  structuredEquipmentRead,
  structuredContractRead,
  structuredOperationalLotRead,
  structuredVehicleRead,

  /// OMO-1 — leitura estruturada do Catálogo comercial (itens e pacotes com
  /// preço). Sem contraparte de escrita: o assistente lê preços, nunca cadastra
  /// nem altera item de catálogo.
  structuredCatalogRead,
  createEvent,
  // FASE 3 — operational writes (never enabled by default; each requires its
  // own capability switch, and every execution is confirmed + read back).
  createClient,
  updateClient,
  updateEquipment,
  createQuote,

  /// IMG-1 — geração de imagem no chat (provedor pago, atrás do backend).
  ///
  /// Declarada como `write` no catálogo porque exige o mesmo ritual do Write
  /// Guard (prepare → confirmação explícita → execução). O resultado, porém,
  /// **não muta o ERP**: o handler reporta `mutatesErp: false`, e é isso que
  /// impede a UI de anunciar uma alteração operacional que não aconteceu.
  generateImage;

  /// Whether [capabilities] currently allows this tool.
  bool isEnabled(AssistantCapabilities capabilities) => switch (this) {
    PlayToolCapability.structuredAgendaRead =>
      capabilities.canExecuteStructuredAgendaRead,
    PlayToolCapability.structuredQuoteRead =>
      capabilities.canExecuteStructuredQuoteRead,
    PlayToolCapability.structuredClientRead =>
      capabilities.canExecuteStructuredClientRead,
    PlayToolCapability.structuredEquipmentRead =>
      capabilities.canExecuteStructuredEquipmentRead,
    PlayToolCapability.structuredContractRead =>
      capabilities.canExecuteStructuredContractRead,
    PlayToolCapability.structuredOperationalLotRead =>
      capabilities.canExecuteStructuredOperationalLotRead,
    PlayToolCapability.structuredVehicleRead =>
      capabilities.canExecuteStructuredVehicleRead,
    PlayToolCapability.structuredCatalogRead =>
      capabilities.canExecuteStructuredCatalogRead,
    PlayToolCapability.createEvent => capabilities.canExecuteCreateEvent,
    PlayToolCapability.createClient => capabilities.canExecuteCreateClient,
    PlayToolCapability.updateClient => capabilities.canExecuteUpdateClient,
    PlayToolCapability.updateEquipment =>
      capabilities.canExecuteUpdateEquipment,
    PlayToolCapability.createQuote => capabilities.canExecuteCreateQuote,
    PlayToolCapability.generateImage => capabilities.canExecuteGenerateImage,
  };
}

/// One capability of the DJ PRO AI, described in a way both the conversation
/// and a future tool-calling loop can consume.
///
/// Nothing here executes anything: the definition is data. The deterministic
/// stack (planner, module query port, agenda tools) keeps owning execution, so
/// this catalogue can never invent a result on its own.
class PlayToolDefinition {
  const PlayToolDefinition({
    required this.id,
    required this.wireName,
    required this.module,
    required this.kind,
    required this.capability,
    required this.abilityPhrase,
    required this.keywords,
    this.parameters = const {},
    this.description = '',
  });

  /// Stable internal id (`agenda.queryAgenda`).
  final String id;

  /// Snake-case name a model would call. Present from day one so the future
  /// tool-calling phase does not have to rename the catalogue.
  final String wireName;

  final PlayModule module;
  final PlayToolKind kind;
  final PlayToolCapability capability;

  /// Natural PT-BR verb phrase used to tell the user what the DJ can do
  /// ("consultar sua agenda"). Written as the continuation of "Posso …".
  final String abilityPhrase;

  /// Folded tokens that map a user turn to this tool. Deterministic matching
  /// only — no model, no embeddings, no phrase catalogue.
  final List<String> keywords;

  /// Serializable parameter schema (JSON-schema shaped) for the future
  /// tool-calling phase.
  final Map<String, Object?> parameters;

  /// One line describing the tool, for logs and future function definitions.
  final String description;

  /// Serializable description. Deterministic key order, so two runs produce
  /// byte-identical output.
  Map<String, Object?> toDeterministicMap() => {
    'id': id,
    'wireName': wireName,
    'module': module.name,
    'kind': kind.name,
    'capability': capability.name,
    'abilityPhrase': abilityPhrase,
    'keywords': List<String>.from(keywords)..sort(),
    'parameters': parameters,
    'description': description,
  };
}

/// A resolved match between a user turn and one catalogue tool.
class PlayToolMatch {
  const PlayToolMatch({required this.tool, required this.matchedKeywords});

  final PlayToolDefinition tool;

  /// Keywords that actually hit, kept for the debug panel and tests.
  final List<String> matchedKeywords;

  bool get isEnabledRelevant => true;

  Map<String, Object?> toDeterministicMap() => {
    'tool': tool.id,
    'matchedKeywords': List<String>.from(matchedKeywords)..sort(),
  };
}
