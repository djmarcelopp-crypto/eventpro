import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/financial/data/repositories/financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_entry_repository.dart';
import 'package:eventpro/features/financial/models/financial_category.dart';
import 'package:eventpro/features/financial/models/financial_entry.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/utils/financial_entry_service.dart';
import 'package:eventpro/features/financial/utils/financial_receipt_service.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/invoice_repository.dart';
import '../models/invoice.dart';
import '../models/invoice_operation_result.dart';
import '../models/invoice_status.dart';

/// Orchestrates the auditable **Estorno de Invoice Paga** flow: an invoice
/// `paid → reversed` with an atomic financial reversal (compensatory entry).
///
/// Consistency invariants (mirroring [InvoicePaidRevenueService]):
/// * the invoice is never left `reversed` without its compensatory entry, nor
///   is a reversal posted without the invoice actually being reversed (single
///   database transaction — any failure rolls back completely);
/// * the **original automatic revenue is never deleted nor altered** — the
///   financial impact is zeroed by a new compensatory `expense` entry of the
///   same value that points back to the original through `reversesEntryId`;
///   `invoice_id` is intentionally NOT reused on the compensatory entry (the
///   1:1 `idx_financial_entries_invoice_id` belongs to the original revenue);
/// * non-duplication is guaranteed at three levels: the unique index
///   `idx_financial_entries_reverses_entry` (1 estorno per original revenue),
///   a `findByReversesEntryId` guard inside the transaction, and the status
///   matrix that already rejects reversing a reversed invoice;
/// * legacy paid invoices (paid before the v31 integration, no revenue linked
///   by `invoice_id`) are **blocked** — no backfill, no retroactive revenue,
///   no quoteId-only guess;
/// * the reversal expense category is a **dedicated system category**
///   (`Estorno de Faturamento`, kind expense) auto-ensured idempotently — the
///   user's own categories are never guessed nor altered.
class InvoiceReversalService {
  InvoiceReversalService({
    required InvoiceRepository invoiceRepository,
    required FinancialEntryService entryService,
    required FinancialCategoryRepository categoryRepository,
    required FinancialEntryRepository entryRepository,
    required AppDatabase database,
    FinancialReceiptService? receiptService,
    DateTime Function()? clock,
  }) : _invoiceRepository = invoiceRepository,
       _entryService = entryService,
       _categoryRepository = categoryRepository,
       _entryRepository = entryRepository,
       _database = database,
       _receiptService = receiptService,
       _clock = clock ?? DateTime.now;

  static const _uuid = Uuid();

  /// Injectable clock — defaults to [DateTime.now], overridable in tests.
  final DateTime Function() _clock;

  final InvoiceRepository _invoiceRepository;
  final FinancialEntryService _entryService;
  final FinancialCategoryRepository _categoryRepository;
  final FinancialEntryRepository _entryRepository;
  final AppDatabase _database;

  /// Opcional para não quebrar chamadas legadas/testes; o provider de produção
  /// sempre injeta. Quando presente, um estorno cancela os recibos ativos da
  /// receita original — o documento continua no histórico, marcado como
  /// cancelado, e nunca mais é reimpresso como válido.
  final FinancialReceiptService? _receiptService;

  /// Reserved system category name for reversal compensations (kind expense).
  /// Never guessed from the user's categories — ensured idempotently when the
  /// first estorno runs.
  static const reversalCategoryName = 'Estorno de Faturamento';

  /// Reverses [invoiceId] and, atomically, posts the compensatory expense.
  Future<InvoiceOperationResult> reverse(String invoiceId) async {
    try {
      return await _database.transaction(() async {
        final invoice = await _invoiceRepository.findById(invoiceId);
        if (invoice == null) {
          return InvoiceOperationResult.notFound();
        }

        // Idempotência: um invoice já estornado nunca volta para `paid`/`issued`.
        if (invoice.status == InvoiceStatus.reversed) {
          return InvoiceOperationResult.alreadyReversed();
        }
        if (invoice.status != InvoiceStatus.paid) {
          return InvoiceOperationResult.cannotReverseNonPaid();
        }

        // A receita automática é localizada EXCLUSIVAMENTE pelo vínculo
        // `invoice_id` (v31) — nunca por `quote_id`.
        final original = await _entryRepository.findByInvoiceId(invoiceId);
        if (original == null) {
          // Cenário legado: invoice paga antes da integração v31.
          return InvoiceOperationResult.noAutomaticRevenue();
        }

        // Defesa extra: a receita original ainda não pode ter estorno.
        final existingReversal = await _entryRepository.findByReversesEntryId(
          original.id,
        );
        if (existingReversal != null) {
          return InvoiceOperationResult.alreadyReversed();
        }

        final category = await _ensureReversalCategory();
        if (category == null) {
          return InvoiceOperationResult.validationFailed(const [
            'Não foi possível preparar a categoria de estorno no Financeiro. '
                'Tente novamente ou procure o administrador.',
          ]);
        }

        final now = _clock();
        final updated = invoice.copyWith(
          status: InvoiceStatus.reversed,
          reversedAt: now,
          updatedAt: now,
        );

        final created = await _entryService.create(
          FinancialEntry(
            // FinancialEntryService assigns the real id via uuid.
            id: 'pending',
            kind: FinancialFlowKind.expense,
            description: _buildDescription(invoice),
            amountCents: original.amountCents,
            date: now,
            categoryId: category.id,
            status: FinancialEntryStatus.paid,
            paidAt: now,
            quoteId: original.quoteId,
            // invoice_id é intencionalmente nulo: o vínculo com o invoice é
            // transitivo através da receita original (reversesEntryId), sem
            // ferir o índice único 1:1 da receita automática.
            invoiceId: null,
            reversesEntryId: original.id,
            createdAt: now,
            updatedAt: now,
          ),
        );
        if (created.entry == null) {
          return InvoiceOperationResult.failure();
        }

        await _invoiceRepository.update(updated);

        // Recibos já emitidos sobre a receita estornada: cancelamento lógico,
        // dentro da mesma transação. O recibo não é apagado e o lançamento
        // original continua intocado.
        await _receiptService?.cancelActiveForEntry(
          original.id,
          reason: 'Estorno da fatura ${invoice.invoiceNumber}',
        );

        return InvoiceOperationResult.success(updated);
      });
    } catch (_) {
      return InvoiceOperationResult.failure();
    }
  }

  /// Deterministic reversal description: the invoice number is enough —
  /// value, quote and link to the original revenue are structured fields.
  String _buildDescription(Invoice invoice) {
    return 'Estorno da fatura ${invoice.invoiceNumber}';
  }

  /// Returns an active `expense` category named [reversalCategoryName],
  /// creating it idempotently when missing. Never touches the user's own
  /// categories. `null` only if the insert itself throws (surfaced as failure
  /// by the caller's catch).
  Future<FinancialCategory?> _ensureReversalCategory() async {
    final existing = await _categoryRepository.listAll();
    for (final category in existing) {
      if (category.active &&
          category.kind == FinancialFlowKind.expense &&
          category.name.trim() == reversalCategoryName) {
        return category;
      }
    }

    final now = _clock();
    final created = FinancialCategory(
      id: _uuid.v7(),
      name: reversalCategoryName,
      kind: FinancialFlowKind.expense,
      createdAt: now,
    );
    await _categoryRepository.insert(created);
    return created;
  }
}
