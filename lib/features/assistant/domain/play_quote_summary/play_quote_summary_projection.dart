import 'quote_public_number.dart';

/// Immutable allowlisted PLAY projection of a quote summary.
///
/// Never carries `quote.id`, CPF/CNPJ, internal notes, bank data or raw ERP
/// objects. Only the public number may identify the quote to the user.
class PlayQuoteSummaryItem {
  factory PlayQuoteSummaryItem({
    required String name,
    required String quantity,
  }) {
    final trimmedName = name.trim();
    final trimmedQuantity = quantity.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'must be non-empty');
    }
    if (trimmedQuantity.isEmpty) {
      throw ArgumentError.value(quantity, 'quantity', 'must be non-empty');
    }
    return PlayQuoteSummaryItem._(
      name: trimmedName,
      quantity: trimmedQuantity,
    );
  }

  const PlayQuoteSummaryItem._({
    required this.name,
    required this.quantity,
  });

  final String name;
  final String quantity;
}

class PlayQuoteSummaryProjection {
  /// Validated factory — rejects invalid payloads instead of silently fixing.
  factory PlayQuoteSummaryProjection({
    required String publicNumber,
    String? clientName,
    String? eventName,
    String? eventType,
    DateTime? eventDate,
    required String statusLabelPt,
    DateTime? validUntil,
    int? totalCents,
    List<PlayQuoteSummaryItem> items = const [],
  }) {
    final number = publicNumber.trim().toUpperCase();
    if (!isCanonicalQuotePublicNumber(number)) {
      throw ArgumentError.value(
        publicNumber,
        'publicNumber',
        'must be canonical ORC-AAAA-NNNN',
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

    if (totalCents != null && totalCents < 0) {
      throw ArgumentError.value(totalCents, 'totalCents', 'must be >= 0');
    }

    if (items.length > 5) {
      throw ArgumentError.value(
        items.length,
        'items',
        'at most 5 items allowed',
      );
    }

    // Rebuild via factory so empty name/quantity are rejected.
    final validatedItems = <PlayQuoteSummaryItem>[
      for (final item in items)
        PlayQuoteSummaryItem(name: item.name, quantity: item.quantity),
    ];

    return PlayQuoteSummaryProjection._(
      publicNumber: number,
      clientName: _optionalTrimmed(clientName),
      eventName: _optionalTrimmed(eventName),
      eventType: _optionalTrimmed(eventType),
      eventDate: _dateOnly(eventDate),
      statusLabelPt: status,
      validUntil: _dateOnly(validUntil),
      totalCents: totalCents,
      items: List.unmodifiable(validatedItems),
    );
  }

  const PlayQuoteSummaryProjection._({
    required this.publicNumber,
    this.clientName,
    this.eventName,
    this.eventType,
    this.eventDate,
    required this.statusLabelPt,
    this.validUntil,
    this.totalCents,
    this.items = const [],
  });

  final String publicNumber;
  final String? clientName;
  final String? eventName;
  final String? eventType;
  final DateTime? eventDate;
  final String statusLabelPt;
  final DateTime? validUntil;
  final int? totalCents;
  final List<PlayQuoteSummaryItem> items;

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
