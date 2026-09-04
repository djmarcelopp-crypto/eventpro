import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/financial/data/repositories/financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_entry_repository.dart';
import 'package:eventpro/features/financial/models/financial_category.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/utils/financial_entry_service.dart';

import '../data/repositories/invoice_repository.dart';
import '../models/invoice.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_status.dart';
import 'invoice_status_transitions.dart';

/// Orchestrates the automatic **Faturamento → Financeiro** integration: when
/// an invoice is marked `paid`, a paid income [FinancialEntry] is created in
/// the same database transaction.
///
/// Consistency invariants:
/// * an invoice is never left `paid` without its automatic revenue, nor is a
///   revenue created without the invoice actually being paid (single atomic
///   transaction);
/// * non-duplication is guaranteed at three levels: the DB unique index
///   `idx_financial_entries_invoice_id`, a `findByInvoiceId` guard inside the
///   transaction, and the status matrix that already rejects re-paying a paid
///   invoice;
/// * the income category is **never guessed**: the payment is blocked with a
///   clear message unless there is exactly one active income category;
/// * the existing financial history is never touched (no backfill, no link,
///   no delete) — this service only acts on payments executed after the
///   feature ships.
class InvoicePaidRevenueService {
  InvoicePaidRevenueService({
    required InvoiceRepository invoiceRepository,
    required FinancialEntryService entryService,
    required FinancialCategoryRepository categoryRepository,
    required FinancialEntryRepository entryRepository,
    required AppDatabase database,
    DateTime Function()? clock,
  }) : _invoiceRepository = invoiceRepository,
       _entryService = entryService,
       _categoryRepository = categoryRepository,
       _entryRepository = entryRepository,
       _database = database,
       _clock = clock ?? DateTime.now;

  /// Injectable clock — defaults to [DateTime.now], overridable in tests.
  final DateTime Function() _clock;

  final InvoiceRepository _invoiceRepository;
  final FinancialEntryService _entryService;
  final FinancialCategoryRepository _categoryRepository;
  final FinancialEntryRepository _entryRepository;
  final AppDatabase _database;

  static const revenueCategoryUnresolvedError =
      'Configure uma categoria de receita ativa no Financeiro para registrar '
      'o pagamento e lançar a receita automática da fatura.';

  /// Pays [invoiceId] and, atomically, posts the automatic income entry.
  Future<InvoiceOperationResult> pay(String invoiceId) async {
    try {
      return await _database.transaction(() async {
        final invoice = await _invoiceRepository.findById(invoiceId);
        if (invoice == null) {
          return InvoiceOperationResult.notFound();
        }

        if (!InvoiceStatusTransitions.canTransition(
          invoice.status,
          InvoiceStatus.paid,
        )) {
          return InvoiceOperationResult.invalidTransition();
        }

        // Idempotência: se a receita automática desta fatura já existe em
        // qualquer fluxo anterior, nunca duplicar.
        final existing = await _entryRepository.findByInvoiceId(invoiceId);
        if (existing != null) {
          return InvoiceOperationResult.invalidTransition();
        }

        final category = await _resolveSingleActiveIncomeCategory();
        if (category == null) {
          return InvoiceOperationResult.validationFailed(const [
            revenueCategoryUnresolvedError,
          ]);
        }

        final now = _clock();
        final updated = invoice.copyWith(
          status: InvoiceStatus.paid,
          paidAt: now,
          updatedAt: now,
        );

        final created = await _entryService.create(
          FinancialEntry(
            // FinancialEntryService assigns the real id via uuid.
            id: 'pending',
            kind: FinancialFlowKind.income,
            description: _buildDescription(invoice),
            amountCents: invoice.totalCents,
            date: now,
            categoryId: category.id,
            status: FinancialEntryStatus.paid,
            paidAt: now,
            quoteId: invoice.quoteId,
            invoiceId: invoiceId,
            createdAt: now,
            updatedAt: now,
          ),
        );
        if (created.entry == null) {
          return InvoiceOperationResult.failure();
        }

        await _invoiceRepository.update(updated);
        return InvoiceOperationResult.success(updated);
      });
    } catch (_) {
      return InvoiceOperationResult.failure();
    }
  }

  /// Deterministic revenue description: the invoice number is enough — amount,
  /// event and invoice link are carried by structured fields.
  String _buildDescription(Invoice invoice) {
    return 'Fatura ${invoice.invoiceNumber}';
  }

  Future<FinancialCategory?> _resolveSingleActiveIncomeCategory() async {
    final categories = await _categoryRepository.listAll();
    final activeIncome = [
      for (final category in categories)
        if (category.active && category.kind == FinancialFlowKind.income)
          category,
    ];
    if (activeIncome.length != 1) {
      return null;
    }
    return activeIncome.first;
  }
}
