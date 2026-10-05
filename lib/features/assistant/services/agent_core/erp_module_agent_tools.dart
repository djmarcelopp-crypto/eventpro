import '../../../contracts/data/repositories/contract_repository.dart';
import '../../../contracts/models/contract.dart';
import '../../../contracts/models/contract_status.dart';
import '../../../equipment/data/repositories/equipment_repository.dart';
import '../../../equipment/data/repositories/quote_equipment_repository.dart';
import '../../../equipment/utils/equipment_availability_service.dart';
import '../../../quotes/data/repositories/quote_repository.dart';
import '../../../quotes/models/quote.dart';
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

    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'totalMatched': matches.length,
        'records': [for (final quote in matches) _quoteRecord(quote)],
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
      'totalCents': quote.totalCents,
    };
  }
}

// ------------------------------------------------------ list_quote_equipment

/// Lists the planned equipment demand (quantities) of a quote.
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

    final lines = await _quoteEquipment.listByQuoteId(quote.id);
    final names = {
      for (final item in await _equipment.listAll()) item.id: item.name,
    };
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      data: {
        'quoteNumber': quote.number,
        'eventName': quote.eventSnapshot.name,
        'totalItems': lines.length,
        'items': [
          for (final line in lines)
            {
              'equipmentId': line.equipmentId,
              'equipmentName': names[line.equipmentId] ?? line.equipmentId,
              'quantity': line.quantity,
            },
        ],
      },
    );
  }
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
