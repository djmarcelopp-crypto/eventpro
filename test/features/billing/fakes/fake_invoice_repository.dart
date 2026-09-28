import 'package:eventpro/features/billing/data/repositories/invoice_repository.dart';
import 'package:eventpro/features/billing/models/invoice.dart';

class FakeInvoiceRepository implements InvoiceRepository {
  FakeInvoiceRepository({List<Invoice>? initialInvoices})
    : _invoices = List<Invoice>.from(initialInvoices ?? const []) {
    // Seed the per-year watermark from any initial auto-numbered invoices so
    // numbering never regresses, even after those invoices are deleted.
    for (final invoice in _invoices) {
      _consumeWatermarkFrom(invoice.invoiceNumber);
    }
  }

  final List<Invoice> _invoices;
  final Map<int, int> _watermark = {};
  var shouldFailOnNextOperation = false;

  void _consumeWatermarkFrom(String number) {
    final match = RegExp(
      r'^INV-(\d{4})-(\d+)$',
    ).firstMatch(number.trim().toUpperCase());
    if (match == null) return;
    final year = int.parse(match.group(1)!);
    final sequence = int.parse(match.group(2)!);
    final current = _watermark[year] ?? 0;
    if (sequence > current) _watermark[year] = sequence;
  }

  @override
  Future<List<Invoice>> listAll() async {
    return List.unmodifiable(_invoices);
  }

  @override
  Future<Invoice?> findById(String id) async {
    for (final invoice in _invoices) {
      if (invoice.id == id) return invoice;
    }
    return null;
  }

  @override
  Future<List<Invoice>> listByQuoteId(String quoteId) async {
    final matches =
        _invoices.where((invoice) => invoice.quoteId == quoteId).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return List.unmodifiable(matches);
  }

  @override
  Future<void> insert(Invoice invoice) async {
    _failIfRequested();
    _invoices.add(invoice);
  }

  @override
  Future<void> update(Invoice invoice) async {
    _failIfRequested();
    final index = _invoices.indexWhere((current) => current.id == invoice.id);
    if (index == -1) {
      throw StateError('Invoice not found for update: ${invoice.id}');
    }
    _invoices[index] = invoice;
  }

  @override
  Future<void> delete(String id) async {
    _failIfRequested();
    final lengthBefore = _invoices.length;
    _invoices.removeWhere((invoice) => invoice.id == id);
    if (_invoices.length == lengthBefore) {
      throw StateError('Invoice not found for delete: $id');
    }
  }

  @override
  Future<int> reserveNextNumber(int year) async {
    _failIfRequested();
    final next = (_watermark[year] ?? 0) + 1;
    _watermark[year] = next;
    return next;
  }

  void _failIfRequested() {
    if (!shouldFailOnNextOperation) return;
    shouldFailOnNextOperation = false;
    throw StateError('Simulated repository failure');
  }
}
