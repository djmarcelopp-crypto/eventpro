import '../../quotes/models/quote.dart';
import '../../quotes/utils/quote_date_formatter.dart';
import '../../quotes/utils/quote_money_display.dart';

/// Presentation helpers that resolve contract commercial data from the
/// linked quote. Read-only: never writes or invents data. When a field is
/// not available the presenter returns a neutral placeholder.
abstract class ContractQuotePresenter {
  static String clientName(Quote? quote) {
    final name = quote?.clientSnapshot.displayName.trim();
    return (name == null || name.isEmpty) ? '—' : name;
  }

  static String eventName(Quote? quote) {
    final name = quote?.eventSnapshot.name?.trim();
    return (name == null || name.isEmpty) ? '—' : name;
  }

  static String eventDate(Quote? quote) {
    final event = quote?.eventSnapshot;
    final date = event?.date;
    if (event == null || date == null) {
      return '—';
    }
    // Faixa quando o evento termina em outro dia; single-day segue idêntico.
    return QuoteDateFormatter.formatRange(date, event.endDate);
  }

  static String value(Quote? quote) {
    return quote == null ? '—' : QuoteMoneyDisplay.format(quote.totalCents);
  }

  static String eventLocal(Quote? quote) {
    final venue = quote?.eventSnapshot.venueName?.trim();
    if (venue != null && venue.isNotEmpty) return venue;
    final address = quote?.eventSnapshot.addressSummary?.trim();
    return (address == null || address.isEmpty) ? '—' : address;
  }

  static String? originNumber(Quote? quote) => quote?.number;
}
