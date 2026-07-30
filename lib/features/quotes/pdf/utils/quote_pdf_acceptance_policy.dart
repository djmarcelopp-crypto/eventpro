import '../../models/quote_status.dart';

abstract class QuotePdfAcceptancePolicy {
  static bool shouldIncludeAcceptanceSection(QuoteStatus status) {
    return switch (status) {
      QuoteStatus.draft || QuoteStatus.sent || QuoteStatus.approved => true,
      QuoteStatus.rejected || QuoteStatus.cancelled => false,
    };
  }
}
