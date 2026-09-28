// Integração Faturamento → Financeiro (v31): quando uma fatura `issued` é
// paga, o InvoicePaidRevenueService cria a receita automática na MESMA
// transação. Cobre: sucesso (valor/categoria/vínculos/data), idempotência,
// bloqueio por categoria não resolvida, estados inválidos e rollback atômico
// quando a gravação da fatura falha depois da receita já inserida.
import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/billing/data/repositories/drift_invoice_repository.dart';
import 'package:eventpro/features/billing/data/repositories/invoice_repository.dart';
import 'package:eventpro/features/billing/models/invoice.dart';
import 'package:eventpro/features/billing/models/invoice_operation_result.dart';
import 'package:eventpro/features/billing/models/invoice_status.dart';
import 'package:eventpro/features/billing/models/invoice_type.dart';
import 'package:eventpro/features/billing/utils/invoice_paid_revenue_service.dart';
import 'package:eventpro/features/financial/data/repositories/drift_financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/drift_financial_entry_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_category_repository.dart';
import 'package:eventpro/features/financial/data/repositories/financial_entry_repository.dart';
import 'package:eventpro/features/financial/models/financial_entry_status.dart';
import 'package:eventpro/features/financial/models/financial_flow_kind.dart';
import 'package:eventpro/features/financial/utils/financial_entry_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Invoice repository wrapper that fails on [update] — used to prove that the
/// automatic revenue is rolled back when the invoice write fails.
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
  group('InvoicePaidRevenueService (Faturamento → Financeiro)', () {
    const fixedNow =
        1785923400000; // instante fixo usado como relógio/data de pagamento
    late AppDatabase database;
    late InvoiceRepository invoiceRepository;
    late FinancialCategoryRepository categoryRepository;
    late FinancialEntryRepository entryRepository;
    late FinancialEntryService entryService;

    Future<void> seedCategory({String id = 'cat-income', bool active = true}) {
      return database.financialCategoriesDao.insertRow(
        FinancialCategoriesCompanion.insert(
          id: id,
          name: 'Entrada Contratual',
          kind: 'income',
          active: active,
          createdAt: fixedNow,
        ),
      );
    }

    Future<void> seedInvoice({
      String id = 'inv-1',
      String invoiceNumber = 'INV-2026-0004',
      InvoiceStatus status = InvoiceStatus.issued,
      int totalCents = 10000,
      DateTime? paidAt,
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
          createdAt: DateTime.fromMillisecondsSinceEpoch(fixedNow),
          updatedAt: DateTime.fromMillisecondsSinceEpoch(fixedNow),
        ),
      );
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
      entryService = FinancialEntryService(
        entryRepository: entryRepository,
        categoryRepository: categoryRepository,
        clock: () => DateTime.fromMillisecondsSinceEpoch(fixedNow),
      );
    });

    InvoicePaidRevenueService buildService({InvoiceRepository? repository}) {
      return InvoicePaidRevenueService(
        invoiceRepository: repository ?? invoiceRepository,
        entryService: entryService,
        categoryRepository: categoryRepository,
        entryRepository: entryRepository,
        database: database,
        clock: () => DateTime.fromMillisecondsSinceEpoch(fixedNow),
      );
    }

    test(
      'pagando uma fatura issued cria a receita automática paga com '
      'valor, categoria, data e vínculos corretos, na mesma operação',
      () async {
        await seedCategory();
        await seedInvoice();

        final result = await buildService().pay('inv-1');

        expect(result.isSuccess, isTrue);
        expect(result.invoice?.status, InvoiceStatus.paid);
        expect(result.invoice?.paidAt, isNotNull);

        final invoice = await invoiceRepository.findById('inv-1');
        expect(invoice?.status, InvoiceStatus.paid);
        expect(invoice?.paidAt, isNotNull);

        final baseNow = DateTime.fromMillisecondsSinceEpoch(fixedNow);
        final expectedCivilDate = DateTime(
          baseNow.year,
          baseNow.month,
          baseNow.day,
        );

        final entry = await entryRepository.findByInvoiceId('inv-1');
        expect(entry, isNotNull);
        expect(entry!.kind, FinancialFlowKind.income);
        expect(entry.amountCents, 10000);
        expect(entry.description, 'Fatura INV-2026-0004');
        expect(entry.categoryId, 'cat-income');
        expect(entry.status, FinancialEntryStatus.paid);
        expect(
          entry.paidAt?.isAtSameMomentAs(
            DateTime.fromMillisecondsSinceEpoch(fixedNow),
          ),
          isTrue,
        );
        expect(entry.date, expectedCivilDate);
        expect(entry.quoteId, 'quote-legado');
        expect(entry.invoiceId, 'inv-1');

        expect(await entryRepository.listAll(), hasLength(1));
      },
    );

    test('a operação repetida nunca duplica a receita', () async {
      await seedCategory();
      await seedInvoice();
      final service = buildService();

      final first = await service.pay('inv-1');
      final second = await service.pay('inv-1');

      expect(first.isSuccess, isTrue);
      expect(second.status, InvoiceOperationStatus.invalidTransition);
      expect(await entryRepository.listAll(), hasLength(1));
    });

    test('sem exatamente uma categoria de receita ativa, o pagamento é '
        'bloqueado e nada é alterado (invoice permanece issued)', () async {
      // Nenhuma categoria.
      await seedInvoice();
      final noCategory = await buildService().pay('inv-1');
      expect(noCategory.status, InvoiceOperationStatus.validationFailed);
      expect(
        noCategory.errors,
        contains(InvoicePaidRevenueService.revenueCategoryUnresolvedError),
      );
      expect(
        (await invoiceRepository.findById('inv-1'))?.status,
        InvoiceStatus.issued,
      );
      expect(await entryRepository.listAll(), isEmpty);

      // Duas categorias de receita ativas — ambíguo, bloqueia.
      await seedCategory(id: 'cat-1');
      await seedCategory(id: 'cat-2');
      final ambiguous = await buildService().pay('inv-1');
      expect(ambiguous.status, InvoiceOperationStatus.validationFailed);
      expect(await entryRepository.listAll(), isEmpty);
    });

    test('fatura inexistente retorna notFound', () async {
      final result = await buildService().pay('missing');
      expect(result.status, InvoiceOperationStatus.notFound);
    });

    test(
      'fatura já paga (histórico legado) não gera receita retroativa',
      () async {
        await seedCategory();
        await seedInvoice(
          status: InvoiceStatus.paid,
          paidAt: DateTime.fromMillisecondsSinceEpoch(fixedNow),
        );

        final result = await buildService().pay('inv-1');

        expect(result.status, InvoiceOperationStatus.invalidTransition);
        expect(await entryRepository.listAll(), isEmpty);
      },
    );

    test(
      'falha ao gravar a fatura depois da receita inserida faz rollback '
      'atômico — invoice permanece issued e nenhuma receita é persistida',
      () async {
        await seedCategory();
        await seedInvoice();

        final result = await buildService(
          repository: _FailingInvoiceUpdateRepository(invoiceRepository),
        ).pay('inv-1');

        expect(result.status, InvoiceOperationStatus.failure);
        expect(
          (await invoiceRepository.findById('inv-1'))?.status,
          InvoiceStatus.issued,
        );
        expect(await entryRepository.findByInvoiceId('inv-1'), isNull);
        expect(await entryRepository.listAll(), isEmpty);
      },
    );
  });
}
