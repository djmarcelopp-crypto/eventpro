import '../play_module_query/play_module.dart';

/// C5.3 — allowlist and bounds policy for selecting OPPER PRO context.
///
/// This policy is the single source of truth for which record attributes may
/// reach the LLM. Expanding it requires explicit PO approval (C5.3 rule).
///
/// OMO-1 (PO-approved): the `quote` allowlist gained the quote's monetary
/// breakdown and its price-bearing item list. `totalCents` alone made the model
/// believe the items had to add up to the total, so a discounted quote could
/// not be reproduced. These are commercial values of the quote itself, already
/// rendered by the detail screen — no PII was added (document, phone, whatsApp,
/// email, localAddress and notes remain excluded).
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
      // Valor de item e composição do total (OMO-1). `totalCents` sozinho não
      // permite reproduzir um orçamento com desconto: sem `discountCents` e
      // `itemsSummary` o modelo só enxerga o total final e conclui que os itens
      // deveriam somá-lo. Nada de PII aqui — são valores comerciais do próprio
      // orçamento, já visíveis na tela de detalhe.
      'subtotalCents',
      'subtotalBRL',
      'discountCents',
      'discountBRL',
      'freightCents',
      'freightBRL',
      'itemsSubtotalCents',
      'itemsCount',
      'itemsSummary',
      'itemsTruncated',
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
    // OMO-1 — catálogo comercial. É a única fonte de preço unitário: sem
    // `priceCents` no contexto o modelo volta a inventar valor. `priceStatus`
    // separa "preço cadastrado" de "item sem preço" para que a pergunta ao
    // usuário seja a resposta certa em vez de R$ 0,00 silencioso.
    PlayModule.catalog: {
      'name',
      'type',
      'isPackage',
      'category',
      'unit',
      'priceCents',
      'priceStatus',
      'isActive',
      'componentsCount',
      'description',
    },
  };

  static Set<String> attributesFor(PlayModule module) =>
      allowedAttributes[module] ?? const <String>{};
}
