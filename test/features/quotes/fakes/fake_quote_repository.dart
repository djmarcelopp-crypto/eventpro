import 'package:eventpro/features/quotes/data/repositories/quote_deletion_result.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';

class FakeQuoteRepository implements QuoteRepository {
  FakeQuoteRepository({List<Quote>? initialQuotes})
    : _quotes = List<Quote>.from(initialQuotes ?? const []);

  final List<Quote> _quotes;
  final Map<int, int> _lastSequenceByYear = {};
  var shouldFailOnNextOperation = false;

  /// When true, the next [insert] throws and the flag clears.
  ///
  /// Distinct from [shouldFailOnNextOperation] on purpose: a test that means
  /// "the persist step fails" must not depend on how many *reads* the caller
  /// performs first — the write surface reads to resolve whether the proposal
  /// already exists, and a generic "next operation" flag would be consumed by
  /// one of those reads.
  var failNextInsert = false;

  /// Quote ids that must be rejected with a blocked deletion (simulated
  /// business dependencies).
  final Set<String> blockedDeletionIds = {};

  @override
  Future<List<Quote>> listAll() async {
    _failIfRequested();
    return List<Quote>.unmodifiable(_quotes);
  }

  @override
  Future<Quote?> findById(String id) async {
    _failIfRequested();
    for (final quote in _quotes) {
      if (quote.id == id) {
        return quote;
      }
    }
    return null;
  }

  @override
  Future<Quote> insert(Quote quote) async {
    if (failNextInsert) {
      failNextInsert = false;
      throw StateError('Simulated insert failure');
    }
    _failIfRequested();
    final year = quote.createdAt.year;
    final nextSequence = (_lastSequenceByYear[year] ?? 0) + 1;
    final number = 'ORC-$year-${nextSequence.toString().padLeft(4, '0')}';
    _lastSequenceByYear[year] = nextSequence;

    final persisted = quote.copyWith(number: number);
    _quotes.add(persisted);
    return persisted;
  }

  @override
  Future<void> update(Quote quote) async {
    _failIfRequested();
    final index = _quotes.indexWhere((current) => current.id == quote.id);
    if (index == -1) {
      throw StateError('Quote not found for update: ${quote.id}');
    }
    _quotes[index] = quote;
  }

  @override
  Future<QuoteDeletionResult> delete(String id) async {
    _failIfRequested();
    final index = _quotes.indexWhere((current) => current.id == id);
    if (index == -1) {
      return const QuoteDeletionResult(status: QuoteDeletionStatus.notFound);
    }
    if (blockedDeletionIds.contains(id)) {
      return const QuoteDeletionResult(
        status: QuoteDeletionStatus.blocked,
        blockReasons: [QuoteDeletionBlockReason.contracts],
      );
    }
    _quotes.removeAt(index);
    return const QuoteDeletionResult(status: QuoteDeletionStatus.deleted);
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) {
      return;
    }
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
