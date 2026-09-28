import '../data/repositories/agenda_block_repository.dart';
import '../models/agenda_occupancy.dart';
import '../../quotes/data/repositories/quote_repository.dart';

/// Read-only agenda occupancy queries for the assistant adapter.
///
/// Uses [AgendaBlockRepository] and [QuoteRepository] only — never DAO.
/// Occupancies are computed the same way as `agendaOccupancyProvider`:
/// proposal/confirmed quotes + manual blocks, sorted by start time.
class AgendaQueryService {
  AgendaQueryService(
    this._blockRepository,
    this._quoteRepository, {
    this.maxScan = defaultMaxScan,
  });

  static const int defaultMaxScan = 500;

  final AgendaBlockRepository _blockRepository;
  final QuoteRepository _quoteRepository;
  final int maxScan;

  /// Occupancy page whose interval overlaps the optional [from, to] window.
  ///
  /// [from]/[to] are inclusive civil days; overlap uses start < end-exclusive.
  Future<AgendaQueryPage> queryWindow({
    DateTime? from,
    DateTime? to,
    required int offset,
    required int limit,
  }) async {
    final safeOffset = offset < 0 ? 0 : offset;
    final safeLimit = limit < 1 ? 1 : limit;
    final windowEnd = to?.add(const Duration(days: 1));

    final all = await _buildOccupancies();
    final scanCapped = all.length > maxScan;
    final scan = scanCapped ? all.take(maxScan).toList(growable: false) : all;

    final matched = scan
        .where((o) => _overlaps(o, from: from, endExclusive: windowEnd))
        .toList(growable: false);

    final page = matched
        .skip(safeOffset)
        .take(safeLimit)
        .toList(growable: false);
    return AgendaQueryPage(
      items: page,
      totalMatched: matched.length,
      scannedCount: scan.length,
      scanCapped: scanCapped,
    );
  }

  Future<List<AgendaOccupancy>> _buildOccupancies() async {
    final quotes = await _quoteRepository.listAll();
    final blocks = await _blockRepository.listAll();

    final occupancies = <AgendaOccupancy>[];
    for (final quote in quotes) {
      final occupancy = AgendaOccupancy.fromQuote(quote);
      if (occupancy != null) occupancies.add(occupancy);
    }
    for (final block in blocks) {
      occupancies.add(AgendaOccupancy.fromBlock(block));
    }
    occupancies.sort((a, b) => a.start.compareTo(b.start));
    return occupancies;
  }

  static bool _overlaps(
    AgendaOccupancy occupancy, {
    required DateTime? from,
    required DateTime? endExclusive,
  }) {
    if (from != null && !occupancy.end.isAfter(from)) return false;
    if (endExclusive != null && !occupancy.start.isBefore(endExclusive)) {
      return false;
    }
    return true;
  }
}

class AgendaQueryPage {
  const AgendaQueryPage({
    required this.items,
    required this.totalMatched,
    required this.scannedCount,
    required this.scanCapped,
  });

  final List<AgendaOccupancy> items;
  final int totalMatched;
  final int scannedCount;
  final bool scanCapped;
}
