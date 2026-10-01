/// One signed contract counted in a revenue forecast.
///
/// Read-only projection: carries only what the user needs to recognise the
/// contract — its public number (when canonical), the frozen event date and the
/// value of the originating quote. Never an ERP id, never the internal
/// `quoteId`.
class PlayRevenueForecastContract {
  const PlayRevenueForecastContract({
    required this.eventDate,
    required this.totalCents,
    this.publicNumber,
  });

  /// Frozen event date (`ContractEventSnapshot.date`). This — not the signing
  /// date — is what places the contract inside the consulted period.
  final DateTime eventDate;

  /// Value of the originating quote, in cents.
  final int totalCents;

  /// `CTR-AAAA-NNNN` when the stored number is canonical; `null` when it is
  /// not. The contract is still counted — only the label is withheld, so a
  /// malformed number never becomes an invented one.
  final String? publicNumber;
}
