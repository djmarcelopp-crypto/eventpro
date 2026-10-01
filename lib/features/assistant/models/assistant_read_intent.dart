/// Deterministic business intents for structured reads (AI-009).
///
/// Independent of the Quotes module — adapters interpret planned queries.
sealed class AssistantReadIntent {
  const AssistantReadIntent();

  String get kind;
}

/// Generic list of quotes, optionally constrained by a status token.
final class ReadQuotesIntent extends AssistantReadIntent {
  const ReadQuotesIntent({this.statusToken, this.limit});

  /// Lexical token (e.g. `aberto`, `rascunho`) — resolved by the planner.
  final String? statusToken;
  final int? limit;

  @override
  String get kind => 'readQuotes';
}

/// Lookup by opaque resource id.
final class ReadQuoteByIdIntent extends AssistantReadIntent {
  const ReadQuoteByIdIntent(this.quoteId);

  final String quoteId;

  @override
  String get kind => 'readQuoteById';
}

/// Lookup by quote number (full `ORC-…` or numeric fragment).
final class ReadQuoteByNumberIntent extends AssistantReadIntent {
  const ReadQuoteByNumberIntent(this.number);

  final String number;

  @override
  String get kind => 'readQuoteByNumber';
}

/// Recent quotes ordered by createdAt descending.
final class ReadRecentQuotesIntent extends AssistantReadIntent {
  const ReadRecentQuotesIntent({this.limit = 5});

  final int limit;

  @override
  String get kind => 'readRecentQuotes';
}

/// Aggregate / count-oriented read (e.g. "quantos estão em aberto").
final class ReadQuoteSummaryIntent extends AssistantReadIntent {
  const ReadQuoteSummaryIntent({this.statusToken});

  final String? statusToken;

  @override
  String get kind => 'readQuoteSummary';
}

/// Quotes matching a customer display name fragment.
final class ReadQuoteByCustomerIntent extends AssistantReadIntent {
  const ReadQuoteByCustomerIntent(this.customerName);

  final String customerName;

  @override
  String get kind => 'readQuoteByCustomer';
}

/// CP-4 — contracts, optionally constrained by a status token.
///
/// Read-only: there is no write intent for contracts anywhere in this file.
final class ReadContractsIntent extends AssistantReadIntent {
  const ReadContractsIntent({this.statusToken, this.limit});

  /// Lexical token (e.g. `assinado`, `rascunho`) — resolved by the planner.
  final String? statusToken;
  final int? limit;

  @override
  String get kind => 'readContracts';
}

/// CP-4 — lookup by contract number (full `CTR-…` or numeric fragment).
final class ReadContractByNumberIntent extends AssistantReadIntent {
  const ReadContractByNumberIntent(this.number);

  final String number;

  @override
  String get kind => 'readContractByNumber';
}

/// CP-5 — operational lots, optionally constrained by status.
///
/// [statusName] is the canonical [OperationalLotStatus] name (`preparing`,
/// `finalized`, …), already resolved by the caller. The shared status lexicon
/// is deliberately **not** extended for lots: it is quote-centric and
/// `_extractStatusToken` matches any key as a substring, so adding tokens there
/// would silently change quote reads. Canonical names keep the two read paths
/// independent.
///
/// Read-only: there is no write intent for operational lots anywhere in this
/// file.
final class ReadOperationalLotsIntent extends AssistantReadIntent {
  const ReadOperationalLotsIntent({this.statusName, this.limit});

  final String? statusName;
  final int? limit;

  @override
  String get kind => 'readOperationalLots';
}

/// CP-5 — lookup by lot number (full `LOT-…` or numeric fragment).
final class ReadOperationalLotByNumberIntent extends AssistantReadIntent {
  const ReadOperationalLotByNumberIntent(this.number);

  final String number;

  @override
  String get kind => 'readOperationalLotByNumber';
}

/// CP-5 — fleet vehicles, optionally constrained by status.
///
/// [statusName] is the canonical [VehicleStatus] name (`available`,
/// `maintenance`, …) — see [ReadOperationalLotsIntent] for why the shared
/// lexicon is not extended here.
///
/// Read-only: there is no write intent for vehicles anywhere in this file.
final class ReadVehiclesIntent extends AssistantReadIntent {
  const ReadVehiclesIntent({this.statusName, this.limit});

  final String? statusName;
  final int? limit;

  @override
  String get kind => 'readVehicles';
}

/// CP-5 — lookup by plate (full or partial).
final class ReadVehicleByPlateIntent extends AssistantReadIntent {
  const ReadVehicleByPlateIntent(this.plate);

  final String plate;

  @override
  String get kind => 'readVehicleByPlate';
}
