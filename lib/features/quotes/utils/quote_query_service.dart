import '../data/repositories/quote_repository.dart';
import '../models/quote.dart';
import '../models/quote_status.dart';

/// Read-only quote queries for the assistant adapter.
///
/// Uses [QuoteRepository] only — never DAO. List operations reuse [listAll]
/// with mandatory pagination and an explicit hard scan cap.
class QuoteQueryService {
  QuoteQueryService(this._repository, {this.maxScan = defaultMaxScan});

  static const int defaultMaxScan = 500;

  final QuoteRepository _repository;
  final int maxScan;

  Future<Quote?> findById(String id) => _repository.findById(id);

  /// Filtered, sorted, paginated quote page.
  ///
  /// When [id] is set, uses [findById] and ignores list scan.
  Future<QuoteQueryPage> query({
    String? id,
    String? number,
    bool numberContains = false,
    QuoteStatus? status,
    Set<QuoteStatus>? statuses,
    String? clientDisplayNameContains,
    String? clientSourceIdEquals,
    DateTime? eventDateFrom,
    DateTime? eventDateTo,
    required int offset,
    required int limit,
    String sortField = 'createdAt',
    bool ascending = false,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;
    final statusSet = {?status, ...?statuses};
    final windowFrom = _dayOnly(eventDateFrom);
    final windowTo = _dayOnly(eventDateTo);

    if (id != null && id.trim().isNotEmpty) {
      final quote = await _repository.findById(id.trim());
      final matched = quote == null
          ? const <Quote>[]
          : _matches(
              quote,
              number: number,
              numberContains: numberContains,
              statusSet: statusSet,
              clientDisplayNameContains: clientDisplayNameContains,
              clientSourceIdEquals: clientSourceIdEquals,
              eventDateFrom: windowFrom,
              eventDateTo: windowTo,
            )
          ? [quote]
          : const <Quote>[];
      return QuoteQueryPage(
        items: matched,
        totalMatched: matched.length,
        scannedCount: matched.length,
        scanCapped: false,
      );
    }

    final all = await _repository.listAll();
    final scanCapped = all.length > maxScan;
    final scan = scanCapped ? all.take(maxScan).toList(growable: false) : all;

    final matched = scan
        .where(
          (q) => _matches(
            q,
            number: number,
            numberContains: numberContains,
            statusSet: statusSet,
            clientDisplayNameContains: clientDisplayNameContains,
            clientSourceIdEquals: clientSourceIdEquals,
            eventDateFrom: windowFrom,
            eventDateTo: windowTo,
          ),
        )
        .toList(growable: false);
    _sortInPlace(matched, sortField: sortField, ascending: ascending);

    final page = matched
        .skip(safeOffset)
        .take(safeLimit)
        .toList(growable: false);
    return QuoteQueryPage(
      items: page,
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  static DateTime? _dayOnly(DateTime? date) {
    if (date == null) return null;
    return DateTime(date.year, date.month, date.day);
  }

  static bool _matches(
    Quote quote, {
    String? number,
    bool numberContains = false,
    required Set<QuoteStatus> statusSet,
    String? clientDisplayNameContains,
    String? clientSourceIdEquals,
    DateTime? eventDateFrom,
    DateTime? eventDateTo,
  }) {
    if (number != null && number.trim().isNotEmpty) {
      final needle = number.trim().toLowerCase();
      final hay = quote.number.toLowerCase();
      if (numberContains) {
        if (!hay.contains(needle)) return false;
      } else if (hay != needle) {
        return false;
      }
    }
    if (statusSet.isNotEmpty && !statusSet.contains(quote.status)) {
      return false;
    }
    if (clientDisplayNameContains != null &&
        clientDisplayNameContains.trim().isNotEmpty) {
      final needle = clientDisplayNameContains.trim().toLowerCase();
      if (!quote.clientSnapshot.displayName.toLowerCase().contains(needle)) {
        return false;
      }
    }
    if (clientSourceIdEquals != null && clientSourceIdEquals.isNotEmpty) {
      if (quote.clientSnapshot.sourceClientId != clientSourceIdEquals) {
        return false;
      }
    }
    if (eventDateFrom != null || eventDateTo != null) {
      final eventDate = quote.eventSnapshot.date;
      if (eventDate == null) return false;

      // Interseção de intervalos, não igualdade de dia: um evento ocupa o
      // intervalo fechado [data inicial, data final]. Um evento de 07 a 09/11
      // PRECISA ser encontrado ao procurar por 08/11 — antes ele era invisível
      // em qualquer busca que não fosse pelo primeiro dia.
      //
      // Com `endDate == null` (todo orçamento anterior à v34) `endCivilDate`
      // devolve a própria data inicial e as duas comparações abaixo reduzem
      // exatamente às de antes: `end < from` vira `start < from` e
      // `start > to` permanece.
      final startDay = DateTime(
        eventDate.year,
        eventDate.month,
        eventDate.day,
      );
      final endDay =
          quote.eventSnapshot.endCivilDate ?? startDay;

      if (eventDateFrom != null && endDay.isBefore(eventDateFrom)) return false;
      if (eventDateTo != null && startDay.isAfter(eventDateTo)) return false;
    }
    return true;
  }

  static void _sortInPlace(
    List<Quote> quotes, {
    required String sortField,
    required bool ascending,
  }) {
    int cmp(Quote a, Quote b) {
      switch (sortField) {
        case 'number':
          return a.number.compareTo(b.number);
        case 'status':
          return a.status.name.compareTo(b.status.name);
        case 'updatedAt':
          return a.updatedAt.compareTo(b.updatedAt);
        case 'createdAt':
        default:
          return a.createdAt.compareTo(b.createdAt);
      }
    }

    quotes.sort((a, b) => ascending ? cmp(a, b) : cmp(b, a));
  }
}

class QuoteQueryPage {
  const QuoteQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<Quote> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}
