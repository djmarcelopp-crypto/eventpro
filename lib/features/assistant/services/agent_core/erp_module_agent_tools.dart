import '../../../contracts/data/repositories/contract_repository.dart';
import '../../../contracts/models/contract.dart';
import '../../../contracts/models/contract_status.dart';
import '../../../equipment/data/repositories/equipment_repository.dart';
import '../../../equipment/data/repositories/quote_equipment_repository.dart';
import '../../../equipment/utils/equipment_availability_service.dart';
import '../../../logistics/data/repositories/quote_vehicle_repository.dart';
import '../../../logistics/data/repositories/vehicle_repository.dart';
import '../../../logistics/models/quote_vehicle.dart';
import '../../../logistics/models/vehicle.dart';
import '../../../operations/data/repositories/operational_lot_repository.dart';
import '../../../operations/models/operational_lot.dart';
import '../../../operations/models/operational_lot_status.dart';
import '../../../quotes/data/repositories/quote_repository.dart';
import '../../../quotes/models/quote.dart';
import '../../../quotes/models/quote_line_item.dart';
import '../../domain/agent_core/agent_core.dart';

/// FASE 2 — real multi-module tools for the Agent Core.
///
/// These handlers exist so the **same brain** can operate Orçamentos, Estoque
/// and Contratos with different tools. They add no business rule of their own:
/// every one of them reads the already-wired domain services and returns their
/// data as structured observations. Nothing here writes the ERP.
///
/// The mission tools are deliberately composable: `find_quote` returns the
/// public quote number, which `list_quote_equipment` and `check_event_contract`
/// accept, so the model can chain them without a hardcoded flow.

// ---------------------------------------------------------------- find_quote

/// Finds quotes by client, event name, public number, status or event date.
class FindQuoteAgentTool implements AgentToolHandler {
  FindQuoteAgentTool(this._quotes);

  final QuoteRepository _quotes;

  @override
  String get name => 'find_quote';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final number = call.stringArg('quoteNumber');
    final client = _fold(call.stringArg('clientContains'));
    final event = _fold(call.stringArg('eventContains'));
    final status = call.stringArg('status')?.trim().toLowerCase();
    final from = _day(call.stringArg('dateFrom'));
    final to = _day(call.stringArg('dateTo')) ?? from;

    final matches = (await _quotes.listAll()).where((quote) {
      if (number != null && !_equalsFold(quote.number, number)) return false;
      if (client != null &&
          !_matchesReference(quote.clientSnapshot.displayName, client)) {
        return false;
      }
      final eventName = quote.eventSnapshot.name ?? '';
      if (event != null && !_matchesReference(eventName, event)) return false;
      if (status != null && quote.status.name.toLowerCase() != status) {
        return false;
      }
      final date = _dayOf(quote.eventSnapshot.date);
      if (from != null && (date == null || date.isBefore(from))) {
        return false;
      }
      if (to != null && (date == null || date.isAfter(to))) return false;
      return true;
    }).toList()..sort((a, b) => _sortKey(b).compareTo(_sortKey(a)));

    // FASE 4D — o schema anuncia `limit`; um argumento anunciado e ignorado
    // seria uma mentira silenciosa para o modelo. Vale para "os 5 últimos".
    final limit = call.intArg('limit');
    final limited = (limit != null && limit > 0 && matches.length > limit)
        ? matches.sublist(0, limit)
        : matches;

    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'totalMatched': limited.length,
        'records': [for (final quote in limited) _quoteRecord(quote)],
      },
    );
  }

  static DateTime _sortKey(Quote quote) =>
      quote.eventSnapshot.date ?? quote.createdAt;

  static Map<String, Object?> _quoteRecord(Quote quote) {
    final eventDate = _dayOf(quote.eventSnapshot.date);
    final eventName = quote.eventSnapshot.name?.trim();
    return {
      'quoteId': quote.id,
      'quoteNumber': quote.number,
      'status': quote.status.name,
      'client': quote.clientSnapshot.displayName,
      if (eventName != null && eventName.isNotEmpty) 'eventName': eventName,
      if (eventDate != null) 'eventDateIso': _isoDay(eventDate),
      // O total sozinho não permite reproduzir o orçamento: `create_quote`
      // calcula `total = Σ itens − desconto + frete`. Publicar subtotal e
      // desconto separados mostra ao modelo que existe um abatimento, em vez
      // de deixá-lo concluir que os itens somam o total.
      'subtotalCents': quote.subtotalCents,
      'discountCents': quote.discountCents,
      'freightCents': quote.freightCents,
      'totalCents': quote.totalCents,
    };
  }
}

// ------------------------------------------------------ list_quote_equipment

/// Lists the commercial items of a quote: the top-level line items and, for
/// each package line, the components included in the package.
///
/// The authoritative source is the quote graph (`quote_line_items` +
/// `quote_line_package_components`) — the exact data the quote detail screen
/// shows (8 items for a quote that shows "ITENS DO ORÇAMENTO (8)"). The
/// physical stock allocation (`quote_equipment`) is only a legacy fallback for
/// quotes that carry no line items at all; it is never a replacement.
class ListQuoteEquipmentAgentTool implements AgentToolHandler {
  ListQuoteEquipmentAgentTool(
    this._quotes,
    this._quoteEquipment,
    this._equipment,
  );

  final QuoteRepository _quotes;
  final QuoteEquipmentRepository _quoteEquipment;
  final EquipmentRepository _equipment;

  @override
  String get name => 'list_quote_equipment';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final quote = await _resolveQuote(
      _quotes,
      number: call.stringArg('quoteNumber'),
      id: call.stringArg('quoteId'),
    );
    if (quote == null) {
      return AgentToolResult.failure(
        callId: call.id,
        name: name,
        error: 'quote_not_found',
      );
    }

    // Os itens do orçamento vivem em `quote_line_items` (o que a tela de
    // detalhe mostra). A tabela `quote_equipment` é alocação física de estoque
    // e fica vazia: usá-la como fonte devolvia "0 itens" para qualquer
    // orçamento real. A alocação só responde quando não há itens comerciais.
    final fromGraph = quote.items.isNotEmpty;
    final items = fromGraph
        ? [for (final item in quote.items) _lineItemData(item)]
        : await _allocationData(quote.id);

    // O resumo monetário acompanha os itens para que o modelo possa conferir a
    // própria lista contra os valores gravados (`Σ itens = subtotalCents`,
    // `subtotalCents − discountCents + freightCents = totalCents`) em vez de
    // deduzir o total a partir dos itens. É isso que permite reproduzir um
    // orçamento com desconto sem inventar preço nem distribuir o total.
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'quoteNumber': quote.number,
        'eventName': quote.eventSnapshot.name,
        'source': fromGraph ? 'quote_graph' : 'stock_allocation',
        'totalItems': items.length,
        'items': items,
        'subtotalCents': quote.subtotalCents,
        'discountCents': quote.discountCents,
        'freightCents': quote.freightCents,
        'totalCents': quote.totalCents,
      },
    );
  }

  /// One top-level quote item. A package keeps its components nested so the
  /// model can distinguish a direct item from a package, the package quantity
  /// from what is inside it, and never receives a flat, structure-destroying
  /// list.
  ///
  /// `unitPriceCents` and `lineTotalCents` are the values actually stored in
  /// `quote_line_items` — the same ones the detail screen renders. Without them
  /// the model could see *which* items a quote has but not *for how much*, and
  /// was forced to either guess a price or collapse the quote into a single
  /// closed item. Package components carry no stored price of their own (their
  /// money lives on the package line), so no component price is invented.
  ///
  /// `catalogItemId` (and the component's own) travel for one reason: a quote
  /// **reproduced** from this read must stay the same commercial object, not a
  /// look-alike with free-typed names. Without the id the clone cannot be
  /// re-priced, cannot be matched back to the catalogue, and loses the package
  /// hierarchy — exactly what `ORC-2026-0013`/`0014` showed (8 items, no
  /// catalogue link, `total_cents = 0`).
  static Map<String, Object?> _lineItemData(QuoteLineItem item) {
    final components = item.packageComponents;
    final catalogItemId = item.catalogItemId;
    final description = item.description;
    return {
      'name': item.name,
      if (catalogItemId != null && catalogItemId.trim().isNotEmpty)
        'catalogItemId': catalogItemId,
      if (description != null && description.trim().isNotEmpty)
        'description': description,
      'quantity': _number(item.quantity),
      'unit': item.unit,
      'unitPriceCents': item.unitPriceCents,
      'lineTotalCents': item.lineTotalCents,
      'isPackage': item.isPackageLine,
      if (components != null && components.isNotEmpty)
        'components': [
          for (final component in components)
            {
              'name': component.name,
              'unit': component.unit,
              if (component.catalogItemId != null &&
                  component.catalogItemId!.trim().isNotEmpty)
                'catalogItemId': component.catalogItemId,
              'typeLabel': component.typeLabel,
              'categoryLabel': component.categoryLabel,
              'quantityPerPackage': _number(component.quantityPerPackage),
              'totalQuantity': _number(
                component.effectiveQuantity(item.quantity),
              ),
            },
        ],
    };
  }

  /// Legacy fallback: the physical stock allocation of the quote. Only used
  /// when the quote graph carries no line items, so pre-existing data keeps
  /// answering instead of silently returning an empty list.
  Future<List<Map<String, Object?>>> _allocationData(String quoteId) async {
    final lines = await _quoteEquipment.listByQuoteId(quoteId);
    if (lines.isEmpty) return const [];
    final names = {
      for (final item in await _equipment.listAll()) item.id: item.name,
    };
    return [
      for (final line in lines)
        {
          'name': names[line.equipmentId] ?? line.equipmentId,
          'quantity': line.quantity,
          'isPackage': false,
          'equipmentId': line.equipmentId,
        },
    ];
  }

  static num _number(double value) =>
      value == value.roundToDouble() ? value.round() : value;
}

// ------------------------------------------------- check_equipment_availability

/// Reads the dynamic availability snapshot of the inventory.
///
/// Availability is computed (never persisted) from owned stock versus
/// overlapping quote demand by [EquipmentAvailabilityService]. Optionally
/// filtered to a set of equipment names.
class CheckEquipmentAvailabilityAgentTool implements AgentToolHandler {
  CheckEquipmentAvailabilityAgentTool(this._availability, this._equipment);

  final EquipmentAvailabilityService _availability;
  final EquipmentRepository _equipment;

  @override
  String get name => 'check_equipment_availability';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final wanted = _splitNames(call.stringArg('equipmentNames'));
    final namesById = {
      for (final item in await _equipment.listAll()) item.id: item.name,
    };

    final available = await _availability.listAll();
    final items = <Map<String, Object?>>[];
    for (final item in available) {
      final name = namesById[item.equipmentId] ?? item.equipmentId;
      if (wanted.isNotEmpty &&
          !wanted.any((term) => _containsFold(name, term))) {
        continue;
      }
      items.add({
        'equipmentId': item.equipmentId,
        'equipmentName': name,
        'totalQuantity': item.totalQuantity,
        'reservedQuantity': item.reservedQuantity,
        'availableQuantity': item.availableQuantity,
        'level': item.level.name,
      });
    }

    final missing = [
      for (final item in items)
        if ((item['availableQuantity']! as int) <= 0)
          item['equipmentName']! as String,
    ];
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'totalMatched': items.length,
        'ready': missing.isEmpty,
        'missing': missing,
        'items': items,
      },
    );
  }
}

// ------------------------------------------------------------- check_event_contract

/// Reads the contract (if any) linked to a quote / event.
class ContractForQuoteAgentTool implements AgentToolHandler {
  ContractForQuoteAgentTool(this._quotes, this._contracts);

  final QuoteRepository _quotes;
  final ContractRepository _contracts;

  @override
  String get name => 'check_event_contract';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final quote = await _resolveQuote(
      _quotes,
      number: call.stringArg('quoteNumber'),
      id: call.stringArg('quoteId'),
      clientContains: call.stringArg('clientContains'),
      eventContains: call.stringArg('eventContains'),
      dateFrom: call.stringArg('dateFrom'),
      dateTo: call.stringArg('dateTo'),
    );
    if (quote == null) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {'found': false, 'reason': 'quote_not_found'},
      );
    }

    final contracts = await _contracts.listByQuoteId(quote.id);
    if (contracts.isEmpty) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {
          'found': false,
          'reason': 'no_contract',
          'quoteNumber': quote.number,
          'client': quote.clientSnapshot.displayName,
          'eventName': quote.eventSnapshot.name,
        },
      );
    }

    final contract = _pickActive(contracts);
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'found': true,
        'quoteNumber': quote.number,
        'client': quote.clientSnapshot.displayName,
        'eventName': quote.eventSnapshot.name,
        'contractNumber': contract.contractNumber,
        'status': contract.status.name,
        'isActive': contract.status.isActive,
        if (contract.signedAt != null)
          'signedAtIso': contract.signedAt!.toUtc().toIso8601String(),
      },
    );
  }

  static Contract _pickActive(List<Contract> contracts) {
    Contract chosen = contracts.first;
    for (final contract in contracts) {
      if (contract.status.isActive) return contract;
      if (contract.createdAt.isAfter(chosen.createdAt)) chosen = contract;
    }
    return chosen;
  }
}

// --------------------------------------------------------- list_event_lots

/// FASE 4B — reads the operational lot(s) linked to a quote / event.
///
/// This closes the FASE 4A gap: the mission could not assert anything about
/// operations because nothing linked the event to its lot. The link already
/// exists in the domain (`operational_lots.quote_id`); this tool only reads it.
/// Read-only: it never creates a lot, advances its status nor closes a
/// checklist.
class ListEventLotsAgentTool implements AgentToolHandler {
  ListEventLotsAgentTool(this._quotes, this._lots);

  final QuoteRepository _quotes;
  final OperationalLotRepository _lots;

  @override
  String get name => 'list_event_lots';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final quote = await _resolveQuote(
      _quotes,
      number: call.stringArg('quoteNumber'),
      id: call.stringArg('quoteId'),
      clientContains: call.stringArg('clientContains'),
      eventContains: call.stringArg('eventContains'),
      dateFrom: call.stringArg('dateFrom'),
      dateTo: call.stringArg('dateTo'),
    );
    if (quote == null) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {'found': false, 'reason': 'quote_not_found'},
      );
    }

    final lots = await _lots.listByQuoteId(quote.id);
    if (lots.isEmpty) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {
          'found': false,
          'reason': 'no_lot',
          'quoteNumber': quote.number,
          'client': quote.clientSnapshot.displayName,
          'eventName': quote.eventSnapshot.name,
        },
      );
    }

    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'found': true,
        'quoteNumber': quote.number,
        'client': quote.clientSnapshot.displayName,
        'eventName': quote.eventSnapshot.name,
        'totalLots': lots.length,
        'lots': [for (final lot in lots) _lotRecord(lot)],
      },
    );
  }

  static Map<String, Object?> _lotRecord(OperationalLot lot) {
    final eventDate = _dayOf(lot.eventDate);
    final eventName = lot.eventName?.trim();
    final venue = lot.venueName?.trim();
    return {
      'number': lot.number,
      'status': lot.status.name,
      'statusLabel': lot.status.label,
      if (eventName != null && eventName.isNotEmpty) 'eventName': eventName,
      if (eventDate != null) 'eventDateIso': _isoDay(eventDate),
      if (venue != null && venue.isNotEmpty) 'venueName': venue,
    };
  }
}

// ----------------------------------------------------- list_event_vehicles

/// FASE 4B — reads the vehicles planned for a quote / event.
///
/// Uses the existing `quote_vehicles` link (Logística) and resolves each
/// vehicle's plate/description/status from the fleet. Read-only: it never
/// registers a vehicle, changes its status nor assigns it to a quote.
class ListEventVehiclesAgentTool implements AgentToolHandler {
  ListEventVehiclesAgentTool(this._quotes, this._quoteVehicles, this._vehicles);

  final QuoteRepository _quotes;
  final QuoteVehicleRepository _quoteVehicles;
  final VehicleRepository _vehicles;

  @override
  String get name => 'list_event_vehicles';

  @override
  AgentToolKind get kind => AgentToolKind.read;

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    final quote = await _resolveQuote(
      _quotes,
      number: call.stringArg('quoteNumber'),
      id: call.stringArg('quoteId'),
      clientContains: call.stringArg('clientContains'),
      eventContains: call.stringArg('eventContains'),
      dateFrom: call.stringArg('dateFrom'),
      dateTo: call.stringArg('dateTo'),
    );
    if (quote == null) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {'found': false, 'reason': 'quote_not_found'},
      );
    }

    final links = await _quoteVehicles.listByQuoteId(quote.id);
    if (links.isEmpty) {
      return AgentToolResult(
        callId: call.id,
        name: name,
        ok: true,
        data: {
          'found': false,
          'reason': 'no_vehicle',
          'quoteNumber': quote.number,
          'client': quote.clientSnapshot.displayName,
          'eventName': quote.eventSnapshot.name,
        },
      );
    }

    final byId = {
      for (final vehicle in await _vehicles.listAll()) vehicle.id: vehicle,
    };
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'found': true,
        'quoteNumber': quote.number,
        'client': quote.clientSnapshot.displayName,
        'eventName': quote.eventSnapshot.name,
        'totalVehicles': links.length,
        'vehicles': [
          for (final link in links) _vehicleRecord(link, byId[link.vehicleId]),
        ],
      },
    );
  }

  static Map<String, Object?> _vehicleRecord(
    QuoteVehicle link,
    Vehicle? vehicle,
  ) {
    final plate = vehicle?.plate.trim();
    final description = vehicle?.description.trim();
    return {
      'vehicleId': link.vehicleId,
      if (plate != null && plate.isNotEmpty) 'plate': plate,
      if (description != null && description.isNotEmpty)
        'description': description,
      if (vehicle != null) 'status': vehicle.status.name,
      if (link.plannedDepartureAt != null)
        'plannedDepartureIso': link.plannedDepartureAt!.toUtc().toIso8601String(),
      if (link.plannedReturnAt != null)
        'plannedReturnIso': link.plannedReturnAt!.toUtc().toIso8601String(),
    };
  }
}

// ----------------------------------------------------------------------- helpers

Future<Quote?> _resolveQuote(
  QuoteRepository quotes, {
  String? number,
  String? id,
  String? clientContains,
  String? eventContains,
  String? dateFrom,
  String? dateTo,
}) async {
  final trimmedId = id?.trim();
  if (trimmedId != null && trimmedId.isNotEmpty) {
    return quotes.findById(trimmedId);
  }
  final trimmedNumber = number?.trim();
  if (trimmedNumber != null && trimmedNumber.isNotEmpty) {
    for (final quote in await quotes.listAll()) {
      if (_equalsFold(quote.number, trimmedNumber)) return quote;
    }
    return null;
  }
  final client = _fold(clientContains);
  final event = _fold(eventContains);
  final from = _day(dateFrom);
  final to = _day(dateTo) ?? from;
  if (client == null && event == null && from == null) return null;
  for (final quote in await quotes.listAll()) {
    if (client != null &&
        !_matchesReference(quote.clientSnapshot.displayName, client)) {
      continue;
    }
    final eventName = quote.eventSnapshot.name ?? '';
    if (event != null && !_matchesReference(eventName, event)) continue;
    final date = _dayOf(quote.eventSnapshot.date);
    if (from != null && (date == null || date.isBefore(from))) continue;
    if (to != null && (date == null || date.isAfter(to))) continue;
    return quote;
  }
  return null;
}

List<String> _splitNames(String? raw) {
  if (raw == null) return const [];
  return [
    for (final part in raw.split(','))
      if (part.trim().isNotEmpty) part.trim(),
  ];
}

String? _fold(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  return trimmed.toLowerCase();
}

bool _equalsFold(String a, String b) =>
    a.trim().toLowerCase() == b.trim().toLowerCase();

bool _containsFold(String haystack, String needle) =>
    haystack.toLowerCase().contains(needle.toLowerCase());

/// A natural-language reference ("casamento do João", "Confere o contrato e os
/// equipamentos do casamento do João") matches a stored name when the whole
/// phrase is present **or** any significant term of the reference is. Structural
/// and token-based: the agent may pass the user's own sentence, still the match
/// lands on the record it names.
bool _matchesReference(String haystack, String needle) {
  final target = haystack.toLowerCase();
  final query = needle.toLowerCase().trim();
  if (query.isEmpty) return true;
  if (target.contains(query)) return true;
  for (final token in query.split(RegExp(r'[^a-z0-9à-ÿ]+'))) {
    if (token.length < 4) continue;
    if (target.contains(token)) return true;
  }
  return false;
}

DateTime? _day(String? iso) => _dayOf(DateTime.tryParse(iso ?? ''));

DateTime? _dayOf(DateTime? value) =>
    value == null ? null : DateTime(value.year, value.month, value.day);

String _isoDay(DateTime value) {
  final y = value.year.toString().padLeft(4, '0');
  final m = value.month.toString().padLeft(2, '0');
  final d = value.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
