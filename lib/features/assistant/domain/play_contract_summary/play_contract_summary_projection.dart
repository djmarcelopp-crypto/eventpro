import '../play_quote_summary/quote_public_number.dart';
import 'contract_public_number.dart';

/// Immutable allowlisted PLAY projection of a contract summary.
///
/// Never carries `contract.id`, `contract.quoteId`, `contract.filePath`,
/// `contract.templateId` or raw ERP objects. Only public numbers
/// (`CTR-…` / `ORC-…`) may identify anything to the user.
///
/// This is a read-only projection: CP-4 grants the assistant no ability to
/// create, edit, approve, cancel or alter a contract, so there is no
/// corresponding command or mutable counterpart.
class PlayContractSummaryProjection {
  /// Validated factory — rejects invalid payloads instead of silently fixing.
  factory PlayContractSummaryProjection({
    required String publicNumber,
    required String statusLabelPt,
    String? quoteNumber,
    DateTime? createdAt,
    DateTime? expiresAt,
    DateTime? signedAt,
  }) {
    final number = publicNumber.trim().toUpperCase();
    if (!isCanonicalContractPublicNumber(number)) {
      throw ArgumentError.value(
        publicNumber,
        'publicNumber',
        'must be canonical CTR-AAAA-NNNN',
      );
    }

    final status = statusLabelPt.trim();
    if (status.isEmpty) {
      throw ArgumentError.value(
        statusLabelPt,
        'statusLabelPt',
        'must be non-empty',
      );
    }

    final quote = _optionalTrimmed(quoteNumber);
    if (quote != null && !isCanonicalQuotePublicNumber(quote)) {
      throw ArgumentError.value(
        quoteNumber,
        'quoteNumber',
        'must be canonical ORC-AAAA-NNNN',
      );
    }

    return PlayContractSummaryProjection._(
      publicNumber: number,
      statusLabelPt: status,
      quoteNumber: quote?.toUpperCase(),
      createdAt: _dateOnly(createdAt),
      expiresAt: _dateOnly(expiresAt),
      signedAt: _dateOnly(signedAt),
    );
  }

  const PlayContractSummaryProjection._({
    required this.publicNumber,
    required this.statusLabelPt,
    this.quoteNumber,
    this.createdAt,
    this.expiresAt,
    this.signedAt,
  });

  final String publicNumber;

  /// Human label in pt-BR (`Rascunho`, `Gerado`, `Enviado`, `Assinado`,
  /// `Cancelado`, `Expirado`).
  final String statusLabelPt;

  /// Public number of the originating quote, when resolvable.
  final String? quoteNumber;
  final DateTime? createdAt;
  final DateTime? expiresAt;

  /// When the contract was signed, if it ever was.
  final DateTime? signedAt;

  static String? _optionalTrimmed(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  static DateTime? _dateOnly(DateTime? value) {
    if (value == null) return null;
    return DateTime(value.year, value.month, value.day);
  }
}
