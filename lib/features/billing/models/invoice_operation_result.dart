import 'invoice.dart';

enum InvoiceOperationStatus {
  success,
  validationFailed,
  quoteNotFound,
  duplicateNumber,
  notFound,
  invalidTransition,
  cannotPayCancelled,
  cannotCancelPaid,
  cannotEditNonDraft,
  cannotDeletePaid,
  cannotDeleteReversed,
  cannotReverseNonPaid,
  alreadyReversed,
  noAutomaticRevenue,
  failure,
}

class InvoiceOperationResult {
  const InvoiceOperationResult._({
    required this.status,
    this.invoice,
    this.errors = const [],
  });

  factory InvoiceOperationResult.success(Invoice invoice) {
    return InvoiceOperationResult._(
      status: InvoiceOperationStatus.success,
      invoice: invoice,
    );
  }

  factory InvoiceOperationResult.validationFailed(List<String> errors) {
    return InvoiceOperationResult._(
      status: InvoiceOperationStatus.validationFailed,
      errors: errors,
    );
  }

  factory InvoiceOperationResult.quoteNotFound() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.quoteNotFound,
    );
  }

  factory InvoiceOperationResult.duplicateNumber() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.duplicateNumber,
    );
  }

  factory InvoiceOperationResult.notFound() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.notFound,
    );
  }

  factory InvoiceOperationResult.invalidTransition() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.invalidTransition,
    );
  }

  factory InvoiceOperationResult.cannotPayCancelled() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotPayCancelled,
    );
  }

  factory InvoiceOperationResult.cannotCancelPaid() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotCancelPaid,
    );
  }

  factory InvoiceOperationResult.cannotEditNonDraft() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotEditNonDraft,
    );
  }

  factory InvoiceOperationResult.cannotDeletePaid() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotDeletePaid,
    );
  }

  factory InvoiceOperationResult.cannotDeleteReversed() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotDeleteReversed,
    );
  }

  /// Estorno attempted on an invoice that is not `paid`.
  factory InvoiceOperationResult.cannotReverseNonPaid() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.cannotReverseNonPaid,
    );
  }

  /// Estorno attempted on an invoice that was already reversed (idempotency).
  factory InvoiceOperationResult.alreadyReversed() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.alreadyReversed,
    );
  }

  /// Estorno blocked for a historical paid invoice with no linked automatic
  /// revenue (legado pre-integração) — no backfill, no retroactive revenue.
  factory InvoiceOperationResult.noAutomaticRevenue() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.noAutomaticRevenue,
    );
  }

  factory InvoiceOperationResult.failure() {
    return const InvoiceOperationResult._(
      status: InvoiceOperationStatus.failure,
    );
  }

  final InvoiceOperationStatus status;
  final Invoice? invoice;
  final List<String> errors;

  bool get isSuccess => status == InvoiceOperationStatus.success;
}
