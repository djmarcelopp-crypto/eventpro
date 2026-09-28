// Integração Estorno de Invoice Paga (v32): quando uma fatura `paid` é
// estornada, o InvoiceReversalService reverte a fatura (paid → reversed) e
// posta o lançamento compensatório de despesa na MESMA transação, apontando
// para a receita original via `reversesEntryId`. Cobre: sucesso (valor/
// categoria sistema/vínculos/data, receita original intacta), resultado
// líquido zero, idempotência, estados inválidos, cenário legado sem receita
// vinculada, reuso da categoria sistema e rollback atômico.
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/billing/data/repositories/drift_invoice_item_repository.dart';
import 'package:eventpro/features/billing/data/repositories/drift_invoice_repository.dart';
import 'package:eventpro/features/billing/data/repositories/invoice_repository.dart';
import 'package:eventpro/features/billing/models/invoice.dart';
import 'package:eventpro/features/billing/models/invoice_operation_result.dart';
import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/models/invoice_type.dart';
import 'package:eventpro/features/billing/utils/invoice_paid_revenue_service.dart';
import 'package:eventpro/features/billing/utils/invoice_reversal_service.dart';
import 'package:eventpro/features/billing/utils/invoice_service.dart';
import 'package:eventpro/features/financial/data/repositories/drift_financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/drift_financial_entry_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_entry_repository.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/utils/financial_entry_service.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// Invoice repository wrapper that fails on [update] — used to prove that the
/// compensatory entry (and the system category created for it) is rolled back
/// when the invoice write fails.
class _FailingInvoiceUpdateRepository implements InvoiceRepository {
  _FailingInvoiceUpdateRepository(this._inner);

  final InvoiceRepository _inner;

  @override
  Future<Invoice?> findById(String id) => _inner.findById(id);

  @override
  Future<List<Invoice>> listAll() => _inner.listAll();

  @override
  Future<List<Invoice>> listByQuoteId(String quoteId) =>
      _inner.listByQuoteId(quoteId);

  @override
  Future<void> insert(Invoice invoice) => _inner.insert(invoice);

  @override
  Future<void> update(Invoice invoice) async {
    throw StateError('simulated invoice update failure');
  }

  @override
  Future<void> delete(String id) => _inner.delete(id);

  @override
  Future<int> reserveNextNumber(int year) => _inner.reserveNextNumber(year);
}

void main() {
  group('InvoiceReversalService (Estorno de Invoice Paga)', () {
    const fixedNow = 1785923400000; // instante fixo usado como relógio/data
    late AppDatabase database;
    late InvoiceRepository invoiceRepository;
    late FinancialCategoryRepository categoryRepository;
    late FinancialEntryRepository entryRepository;
    late FinancialEntryService entryService;

    DateTime now() => DateTime.fromMillisecondsSinceEpoch(fixedNow);

    Future<void> seedExpenseCategory({
      String id = 'cat-expense-user',
      String name = 'Transporte',
      bool active = true,
    }) {
      return database.financialCategoriesDao.insertRow(
        FinancialCategoriesCompanion.insert(
          id: id,
          name: name,
          kind: 'expense',
          active: active,
          createdAt: fixedNow,
        ),
      );
    }

    Future<void> seedInvoice({
      String id = 'inv-1',
      String invoiceNumber = 'INV-2026-0004',
      InvoiceStatus status = InvoiceStatus.paid,
      int totalCents = 10000,
      DateTime? paidAt,
      DateTime? reversedAt,
    }) async {
      await invoiceRepository.insert(
        Invoice(
          id: id,
          quoteId: 'quote-legado',
          invoiceNumber: invoiceNumber,
          type: InvoiceType.service,
          status: status,
          subtotalCents: totalCents,
          taxCents: 0,
          discountCents: 0,
          totalCents: totalCents,
          paidAt: paidAt,
          reversedAt: reversedAt,
          createdAt: now(),
          updatedAt: now(),
        ),
      );
    }

    /// Cria a receita automática real (fluxo v31) para a fatura [invoiceId]:
    /// fatura issued → pay(). A fatura deve estar `issued` para pagar. A
    /// categoria de receita ativa única é semeada no [setUp].
    Future<Invoice> seedAutomaticRevenue(String invoiceId) async {
      await seedInvoice(
        id: invoiceId,
        status: InvoiceStatus.issued,
        invoiceNumber: invoiceId == 'inv-1' ? 'INV-2026-0004' : 'INV-2026-0005',
      );
      final paid = InvoicePaidRevenueService(
        invoiceRepository: invoiceRepository,
        entryService: entryService,
        categoryRepository: categoryRepository,
        entryRepository: entryRepository,
        database: database,
        clock: now,
      );
      final result = await paid.pay(invoiceId);
      expect(result.isSuccess, isTrue);
      return result.invoice!;
    }

    setUp(() async {
      database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      // FK desligado apenas para simplificar o seed de fatura sem orçamento;
      // a transação e a semântica testadas não dependem das FKs de quote.
      await database.customStatement('PRAGMA foreign_keys = OFF');

      invoiceRepository = DriftInvoiceRepository(database);
      categoryRepository = DriftFinancialCategoryRepository(database);
      entryRepository = DriftFinancialEntryRepository(database);
      // Receita automática (pay) exige exatamente uma categoria de receita
      // ativa — semeada uma única vez para todo o grupo.
      await database.financialCategoriesDao.insertRow(
        FinancialCategoriesCompanion.insert(
          id: 'cat-income',
          name: 'Entrada Contratual',
          kind: 'income',
          active: true,
          createdAt: fixedNow,
        ),
      );
      entryService = FinancialEntryService(
        entryRepository: entryRepository,
        categoryRepository: categoryRepository,
        clock: now,
      );
    });

    InvoiceReversalService buildService({InvoiceRepository? repository}) {
      return InvoiceReversalService(
        invoiceRepository: repository ?? invoiceRepository,
        entryService: entryService,
        categoryRepository: categoryRepository,
        entryRepository: entryRepository,
        database: database,
        clock: now,
      );
    }

    test('estornando uma fatura paga: invoice → reversed, receita original '
        'intacta e lançamento compensatório vinculado a ela (resultado líquido '
        'zero, categoria de sistema criada)', () async {
      final paid = await seedAutomaticRevenue('inv-1');
      expect(paid.status, InvoiceStatus.paid);
      // Categoria de despesa do usuário existe — o serviço NÃO deve usá-la.
      await seedExpenseCategory();

      final result = await buildService().reverse('inv-1');

      expect(result.isSuccess, isTrue);
      expect(result.invoice?.status, InvoiceStatus.reversed);
      expect(result.invoice?.reversedAt?.isAtSameMomentAs(now()), isTrue);

      final invoice = await invoiceRepository.findById('inv-1');
      expect(invoice?.status, InvoiceStatus.reversed);
      expect(invoice?.paidAt, isNotNull); // histórico de pagamento mantido
      expect(invoice?.reversedAt?.isAtSameMomentAs(now()), isTrue);

      // Receita original permanece exatamente como estava.
      final original = await entryRepository.findByInvoiceId('inv-1');
      expect(original, isNotNull);
      expect(original!.kind, FinancialFlowKind.income);
      expect(original.amountCents, 10000);
      expect(original.invoiceId, 'inv-1');
      expect(original.reversesEntryId, isNull);

      // Lançamento compensatório vinculado à receita original.
      final compensation = await entryRepository.findByReversesEntryId(
        original.id,
      );
      expect(compensation, isNotNull);
      expect(compensation!.kind, FinancialFlowKind.expense);
      expect(compensation.amountCents, original.amountCents);
      expect(compensation.description, 'Estorno da fatura INV-2026-0004');
      expect(compensation.quoteId, original.quoteId);
      expect(compensation.quoteId, 'quote-legado');
      expect(compensation.invoiceId, isNull); // não reusa o índice 1:1
      expect(compensation.reversesEntryId, original.id);
      expect(compensation.status.name, 'paid');

      // Categoria de sistema de estorno criada (não a do usuário).
      final categories = await categoryRepository.listAll();
      final reversalCategory = categories
          .where(
            (category) =>
                category.name == InvoiceReversalService.reversalCategoryName &&
                category.kind == FinancialFlowKind.expense,
          )
          .toList();
      expect(reversalCategory, hasLength(1));
      expect(compensation.categoryId, reversalCategory.single.id);
      expect(compensation.categoryId, isNot('cat-expense-user'));

      // Resultado líquido zero na operação.
      final entries = await entryRepository.listAll();
      final incomeSum = entries
          .where((entry) => entry.kind == FinancialFlowKind.income)
          .fold<int>(0, (sum, entry) => sum + entry.amountCents);
      final expenseSum = entries
          .where((entry) => entry.kind == FinancialFlowKind.expense)
          .fold<int>(0, (sum, entry) => sum + entry.amountCents);
      expect(incomeSum, expenseSum);
    });

    test('a operação repetida nunca cria um segundo estorno', () async {
      await seedAutomaticRevenue('inv-1');
      final service = buildService();

      final first = await service.reverse('inv-1');
      final second = await service.reverse('inv-1');

      expect(first.isSuccess, isTrue);
      expect(second.status, InvoiceOperationStatus.alreadyReversed);

      final entries = await entryRepository.listAll();
      final reversals = entries
          .where((entry) => entry.reversesEntryId != null)
          .toList();
      expect(reversals, hasLength(1));
    });

    test('fatura draft/issued/cancelled não pode ser estornada', () async {
      for (final status in [
        InvoiceStatus.draft,
        InvoiceStatus.issued,
        InvoiceStatus.cancelled,
      ]) {
        await seedInvoice(id: 'inv-${status.name}', status: status);
        final result = await buildService().reverse('inv-${status.name}');
        expect(
          result.status,
          InvoiceOperationStatus.cannotReverseNonPaid,
          reason: 'estado $status',
        );
        expect(
          (await invoiceRepository.findById('inv-${status.name}'))?.status,
          status,
        );
      }
      expect(await entryRepository.listAll(), isEmpty);
    });

    test('cenário legado (paga antes da integração, sem receita vinculada por '
        'invoiceId) bloqueia com mensagem clara e nada é alterado', () async {
      // Categoria de despesa do usuário NÃO precisa existir para o legado
      // ser bloqueado: apenas a fatura paga é semeada.
      await seedInvoice(status: InvoiceStatus.paid, paidAt: now());

      final result = await buildService().reverse('inv-1');

      expect(result.status, InvoiceOperationStatus.noAutomaticRevenue);
      expect(
        (await invoiceRepository.findById('inv-1'))?.status,
        InvoiceStatus.paid,
      );
      expect(await entryRepository.listAll(), isEmpty);
      final categories = await categoryRepository.listAll();
      expect(
        categories.where(
          (category) =>
              category.name == InvoiceReversalService.reversalCategoryName,
        ),
        isEmpty,
      );
    });

    test(
      'uma segunda fatura paga estornada REUSA a categoria de sistema '
      '(sem duplicar) e receita original continua única por invoiceId',
      () async {
        await seedAutomaticRevenue('inv-1');
        await buildService().reverse('inv-1');
        final paid2 = await seedAutomaticRevenue('inv-2');
        expect(paid2.status, InvoiceStatus.paid);

        final second = await buildService().reverse('inv-2');
        expect(second.isSuccess, isTrue);

        final categories = await categoryRepository.listAll();
        final reversalCategories = categories
            .where(
              (category) =>
                  category.name ==
                      InvoiceReversalService.reversalCategoryName &&
                  category.kind == FinancialFlowKind.expense,
            )
            .toList();
        expect(reversalCategories, hasLength(1));

        // 1 receita automática por fatura segue valendo.
        expect(await entryRepository.findByInvoiceId('inv-1'), isNotNull);
        expect(await entryRepository.findByInvoiceId('inv-2'), isNotNull);
        final incomeWithInvoice = (await entryRepository.listAll())
            .where((entry) => entry.invoiceId != null)
            .length;
        expect(incomeWithInvoice, 2);
      },
    );

    test('falha ao gravar a fatura depois do lançamento compensatório inserido '
        'faz rollback atômico — invoice permanece paid, sem estorno e sem '
        'categoria de sistema persistida', () async {
      await seedAutomaticRevenue('inv-1');
      final original = await entryRepository.findByInvoiceId('inv-1');

      final result = await buildService(
        repository: _FailingInvoiceUpdateRepository(invoiceRepository),
      ).reverse('inv-1');

      expect(result.status, InvoiceOperationStatus.failure);
      expect(
        (await invoiceRepository.findById('inv-1'))?.status,
        InvoiceStatus.paid,
      );
      expect(await entryRepository.findByReversesEntryId(original!.id), isNull);
      final entries = await entryRepository.listAll();
      expect(entries.where((entry) => entry.reversesEntryId != null), isEmpty);
      final categories = await categoryRepository.listAll();
      expect(
        categories.where(
          (category) =>
              category.name == InvoiceReversalService.reversalCategoryName,
        ),
        isEmpty,
      );
    });

    test('excluir é recusado para fatura paga E estornada — o vínculo '
        'financeiro (financial_entries.invoice_id) permanece intacto, sem '
        'receita órfã', () async {
      // `financial_entries.invoice_id` é ON DELETE SET NULL: se o delete
      // físico fosse permitido, a receita original perderia o vínculo com a
      // fatura e a cadeia de auditoria do estorno se romperia. O domínio
      // recusa paid/reversed exatamente para proteger isso.
      final invoiceService = InvoiceService(
        invoiceRepository: invoiceRepository,
        itemRepository: DriftInvoiceItemRepository(database),
        quoteRepository: DriftQuoteRepository(database),
        clock: now,
      );

      await seedAutomaticRevenue('inv-1');
      final revenue = await entryRepository.findByInvoiceId('inv-1');
      expect(revenue, isNotNull);
      expect(revenue!.kind, FinancialFlowKind.income);

      // Paga: exclusão física recusada.
      final paidDelete = await invoiceService.delete('inv-1');
      expect(paidDelete.status, InvoiceOperationStatus.cannotDeletePaid);

      // Estornada: exclusão física também recusada (histórico preservado).
      final reversed = await buildService().reverse('inv-1');
      expect(reversed.isSuccess, isTrue);
      final reversedDelete = await invoiceService.delete('inv-1');
      expect(
        reversedDelete.status,
        InvoiceOperationStatus.cannotDeleteReversed,
      );

      // Fatura e os DOIS lançamentos continuam existindo, com os vínculos
      // preservados: a receita aponta para a fatura, e o compensatório aponta
      // para a receita original.
      expect(await invoiceRepository.findById('inv-1'), isNotNull);
      final stillLinked = await entryRepository.findByInvoiceId('inv-1');
      expect(stillLinked, isNotNull);
      expect(stillLinked!.id, revenue.id);
      expect(
        await entryRepository.findByReversesEntryId(revenue.id),
        isNotNull,
      );
    });
  });
}
