import '../play_module_query/play_module.dart';

/// C5.3 — allowlist and bounds policy for selecting OPPERAI context.
///
/// This policy is the single source of truth for which record attributes may
/// reach the LLM. Expanding it requires explicit PO approval (C5.3 rule).
class PlayModelContextPolicy {
  const PlayModelContextPolicy._();

  /// Maximum records selected per module (already paginated upstream).
  static const int maxRecordsPerModule = 8;

  /// Maximum serialized context characters per turn.
  static const int maxContextChars = 2400;

  static const int maxAttributesPerRecord = 12;

  /// Allowlisted attributes per module. PII (document, phone, whatsApp,
  /// email, localAddress, notes) is deliberately absent.
  static const Map<PlayModule, Set<String>> allowedAttributes = {
    PlayModule.agenda: {
      'title',
      'kind',
      'startIso',
      'endIso',
      'scope',
      'venue',
    },
    PlayModule.client: {'name', 'tradeName', 'type', 'city'},
    PlayModule.quote: {
      'number',
      'status',
      'clientDisplayName',
      'eventName',
      'eventType',
      'eventDateIso',
      'validUntilIso',
      'totalCents',
      'item0Name',
      'item0Quantity',
      'item1Name',
      'item1Quantity',
      'item2Name',
      'item2Quantity',
      'item3Name',
      'item3Quantity',
      'item4Name',
      'item4Quantity',
    },
    // C5.11 — inventory allowlist. No ERP id, photo reference or internal
    // timestamps. Availability facts are computed, never fabricated.
    PlayModule.equipment: {
      'name',
      'code',
      'serialNumber',
      'category',
      'status',
      'totalQuantity',
      'availableQuantity',
      'level',
      'inMaintenance',
    },
  };

  static Set<String> attributesFor(PlayModule module) =>
      allowedAttributes[module] ?? const <String>{};
}
