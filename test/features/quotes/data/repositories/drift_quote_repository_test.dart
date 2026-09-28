import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_deletion_result.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_package_component_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:eventpro/features/quotes/utils/quote_event_revision_service.dart';
import 'package:flutter_test/flutter_test.dart';

Quote _buildQuote({
  required String id,
  DateTime? createdAt,
  List<QuoteLineItem>? items,
  QuoteCompanySnapshot? companySnapshot,
  QuoteStatus status = QuoteStatus.draft,
  QuoteEventSnapshot? eventSnapshot,
}) {
  final created = createdAt ?? DateTime(2026, 7, 13, 10, 0);
  return Quote(
    id: id,
    number: 'IGNORED',
    status: status,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.individual,
      displayName: 'Maria Silva',
      phone: '67999998888',
    ),
    eventSnapshot:
        eventSnapshot ??
        const QuoteEventSnapshot(name: 'Casamento', guestCount: 100),
    items:
        items ??
        [
          QuoteLineItem(
            catalogItemId: 'item-1',
            name: 'Caixa de som',
            unit: 'Unidade',
            quantity: 2,
            unitPriceCents: 15000,
            lineTotalCents: 30000,
          ),
        ],
    subtotalCents: 30000,
    discountCents: 0,
    freightCents: 0,
    totalCents: 30000,
    statusHistory: [
      QuoteStatusHistoryEntry(
        previousStatus: null,
        newStatus: QuoteStatus.draft,
        changedAt: created,
      ),
    ],
    notes: 'Nota pública',
    internalNotes: 'Nota interna',
    companySnapshot: companySnapshot,
    createdAt: created,
    updatedAt: created,
  );
}

QuoteCompanySnapshot _companySnapshot() {
  return QuoteCompanySnapshot(
    identification: const QuoteCompanyIdentification(
      tradeName: 'DJ Marcelo PP',
      cnpjDigits: '11222333000181',
    ),
    contact: const QuoteCompanyContact(phoneDigits: '67999990000'),
    address: const QuoteCompanyAddress(city: 'Campo Grande', state: 'MS'),
    legalRepresentative: const QuoteCompanyLegalRepresentative(
      fullName: 'Marcelo PP',
      cpfDigits: '52998224725',
    ),
    payment: const QuoteCompanyPayment(beneficiaryName: 'DJ Marcelo PP'),
    captureStatus: QuoteCompanyCaptureStatus.configured,
    capturedAt: DateTime(2026, 7, 13, 9, 0),
  );
}

void main() {
  group('DriftQuoteRepository', () {
    late Directory tempDir;
    late File dbFile;
    late AppDatabase database;
    late DriftQuoteRepository repository;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('quote_repo_test_');
      dbFile = File('${tempDir.path}/eventpro.sqlite');
      database = AppDatabase.forTesting(dbFile);
      repository = DriftQuoteRepository(database);
    });

    tearDown(() async {
      await database.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test(
      'insert atribui número sequencial ORC-AAAA-NNNN e persiste o grafo',
      () async {
        final first = await repository.insert(_buildQuote(id: 'quote-1'));
        final second = await repository.insert(_buildQuote(id: 'quote-2'));

        expect(first.number, 'ORC-2026-0001');
        expect(second.number, 'ORC-2026-0002');

        final loaded = await repository.findById('quote-1');
        expect(loaded?.number, 'ORC-2026-0001');
        expect(loaded?.clientSnapshot.displayName, 'Maria Silva');
        expect(loaded?.eventSnapshot.name, 'Casamento');
        expect(loaded?.items.single.name, 'Caixa de som');
        expect(loaded?.statusHistory, hasLength(1));
      },
    );

    test('sequência reinicia por ano', () async {
      final quote2025 = await repository.insert(
        _buildQuote(id: 'quote-2025', createdAt: DateTime(2025, 12, 31)),
      );
      final quote2026a = await repository.insert(
        _buildQuote(id: 'quote-2026-a', createdAt: DateTime(2026, 1, 1)),
      );
      final quote2026b = await repository.insert(
        _buildQuote(id: 'quote-2026-b', createdAt: DateTime(2026, 5, 1)),
      );

      expect(quote2025.number, 'ORC-2025-0001');
      expect(quote2026a.number, 'ORC-2026-0001');
      expect(quote2026b.number, 'ORC-2026-0002');
    });

    test('listAll retorna orçamentos ordenados com grafo completo', () async {
      await repository.insert(
        _buildQuote(id: 'quote-a', createdAt: DateTime(2026, 1, 1)),
      );
      await repository.insert(
        _buildQuote(id: 'quote-b', createdAt: DateTime(2026, 1, 2)),
      );

      final all = await repository.listAll();

      expect(all.map((quote) => quote.id).toList(), ['quote-a', 'quote-b']);
      expect(all.every((quote) => quote.items.isNotEmpty), isTrue);
    });

    test(
      'insert e leitura de pacote persistem componentes atomicamente',
      () async {
        final quote = _buildQuote(
          id: 'quote-pkg',
          items: [
            QuoteLineItem(
              name: 'Pacote Festa',
              unit: 'pacote',
              quantity: 1,
              unitPriceCents: 90000,
              lineTotalCents: 90000,
              packageComponents: const [
                QuotePackageComponentSnapshot(
                  catalogItemId: 'component-1',
                  name: 'Caixa',
                  unit: 'un',
                  typeLabel: 'Equipamento',
                  categoryLabel: 'Som',
                  quantityPerPackage: 2,
                ),
                QuotePackageComponentSnapshot(
                  catalogItemId: 'component-2',
                  name: 'Mesa de som',
                  unit: 'un',
                  typeLabel: 'Equipamento',
                  categoryLabel: 'Som',
                  quantityPerPackage: 1,
                ),
              ],
            ),
          ],
        );

        await repository.insert(quote);

        final loaded = await repository.findById('quote-pkg');
        expect(loaded?.items.single.isPackageLine, isTrue);
        expect(loaded?.items.single.packageComponents, hasLength(2));
        expect(
          loaded?.items.single.packageComponents!.map((c) => c.catalogItemId),
          ['component-1', 'component-2'],
        );
      },
    );

    test(
      'insert persiste companySnapshot completo com representante e pagamento',
      () async {
        final quote = _buildQuote(
          id: 'quote-company',
          companySnapshot: _companySnapshot(),
        );

        await repository.insert(quote);

        final loaded = await repository.findById('quote-company');
        expect(loaded?.companySnapshot, isNotNull);
        expect(
          loaded?.companySnapshot!.legalRepresentative?.fullName,
          'Marcelo PP',
        );
        expect(
          loaded?.companySnapshot!.payment?.beneficiaryName,
          'DJ Marcelo PP',
        );
      },
    );

    test('insert sem companySnapshot mantém null na leitura', () async {
      await repository.insert(_buildQuote(id: 'quote-no-company'));

      final loaded = await repository.findById('quote-no-company');
      expect(loaded?.companySnapshot, isNull);
    });

    test(
      'insert persiste o honoreeName e findById hidrata o campo',
      () async {
        await repository.insert(
          _buildQuote(
            id: 'quote-honoree',
            eventSnapshot: const QuoteEventSnapshot(
              name: '15 Anos',
              type: 'Baile de Debutantes',
              guestCount: 200,
              honoreeName: 'Maria Vitória',
            ),
          ),
        );

        final loaded = await repository.findById('quote-honoree');
        expect(loaded?.eventSnapshot.honoreeName, 'Maria Vitória');
        expect(loaded?.eventSnapshot.name, '15 Anos');
        expect(loaded?.eventSnapshot.guestCount, 200);
      },
    );

    test('insert sem honoreeName mantém null na leitura', () async {
      await repository.insert(_buildQuote(id: 'quote-no-honoree'));

      final loaded = await repository.findById('quote-no-honoree');
      expect(loaded?.eventSnapshot.honoreeName, isNull);
    });

    test('update persiste a correção do honoreeName', () async {
      final inserted = await repository.insert(
        _buildQuote(id: 'quote-honoree-upd'),
      );

      await repository.update(
        inserted.copyWith(
          eventSnapshot: inserted.eventSnapshot.copyWith(
            honoreeName: 'Maria Vitória',
          ),
        ),
      );

      final loaded = await repository.findById('quote-honoree-upd');
      expect(loaded?.eventSnapshot.honoreeName, 'Maria Vitória');
    });

    test('update permite limpar o honoreeName', () async {
      final inserted = await repository.insert(
        _buildQuote(
          id: 'quote-honoree-clear',
          eventSnapshot: const QuoteEventSnapshot(
            name: '15 Anos',
            honoreeName: 'Maria Vitória',
          ),
        ),
      );

      await repository.update(
        inserted.copyWith(
          eventSnapshot: inserted.eventSnapshot.copyWith(
            clearHonoreeName: true,
          ),
        ),
      );

      final loaded = await repository.findById('quote-honoree-clear');
      expect(loaded?.eventSnapshot.honoreeName, isNull);
    });

    test(
      'update substitui linhas, histórico e snapshots preservando id/number/createdAt',
      () async {
        final inserted = await repository.insert(_buildQuote(id: 'quote-upd'));

        final updated = inserted.copyWith(
          clientSnapshot: const QuoteClientSnapshot(
            type: QuoteClientType.individual,
            displayName: 'Cliente Atualizado',
          ),
          items: [
            QuoteLineItem(
              name: 'Novo item',
              unit: 'un',
              quantity: 1,
              unitPriceCents: 1000,
              lineTotalCents: 1000,
            ),
            QuoteLineItem(
              name: 'Segundo item',
              unit: 'un',
              quantity: 2,
              unitPriceCents: 2000,
              lineTotalCents: 4000,
            ),
          ],
          statusHistory: [
            ...inserted.statusHistory,
            QuoteStatusHistoryEntry(
              previousStatus: QuoteStatus.draft,
              newStatus: QuoteStatus.sent,
              changedAt: DateTime(2026, 7, 14),
            ),
          ],
          notes: 'Atualizado',
        );

        await repository.update(updated);

        final loaded = await repository.findById('quote-upd');
        expect(loaded?.id, inserted.id);
        expect(loaded?.number, inserted.number);
        expect(loaded?.createdAt, inserted.createdAt);
        expect(loaded?.clientSnapshot.displayName, 'Cliente Atualizado');
        expect(loaded?.items, hasLength(2));
        expect(loaded?.items.map((i) => i.name).toList(), [
          'Novo item',
          'Segundo item',
        ]);
        expect(loaded?.statusHistory, hasLength(2));
        expect(loaded?.notes, 'Atualizado');
      },
    );

    test(
      'update de orçamento inexistente lança StateError sem persistir nada',
      () async {
        final ghost = _buildQuote(id: 'missing');

        await expectLater(repository.update(ghost), throwsA(isA<StateError>()));

        expect(await repository.findById('missing'), isNull);
      },
    );

    test(
      'falha na inserção não avança a sequência nem deixa linhas parciais',
      () async {
        final first = await repository.insert(_buildQuote(id: 'quote-dup'));
        expect(first.number, 'ORC-2026-0001');

        // A segunda tentativa reutiliza o mesmo id de orçamento (violação de
        // PK) para forçar falha após a reserva do número na transação.
        await expectLater(
          repository.insert(_buildQuote(id: 'quote-dup')),
          throwsA(anything),
        );

        final sequenceRow = await (database.select(
          database.quoteNumberSequences,
        )..where((row) => row.year.equals(2026))).getSingle();
        expect(sequenceRow.lastSequence, 1);

        final quotes = await database.select(database.quotes).get();
        expect(quotes, hasLength(1));
        expect(quotes.single.number, 'ORC-2026-0001');

        final nextInsert = await repository.insert(
          _buildQuote(id: 'quote-after-failure'),
        );
        expect(nextInsert.number, 'ORC-2026-0002');
      },
    );

    test('close and reopen database preserva orçamentos e sequência', () async {
      await repository.insert(_buildQuote(id: 'quote-persist'));
      await database.close();

      final reopenedDb = AppDatabase.forTesting(dbFile);
      addTearDown(reopenedDb.close);
      final reopenedRepository = DriftQuoteRepository(reopenedDb);

      final quotes = await reopenedRepository.listAll();
      expect(quotes, hasLength(1));
      expect(quotes.single.number, 'ORC-2026-0001');

      final next = await reopenedRepository.insert(
        _buildQuote(id: 'quote-after-reopen'),
      );
      expect(next.number, 'ORC-2026-0002');
    });

    test(
      'insert e update persistem revision, responsibleName, paymentTerms e revision changes',
      () async {
        final quote = _buildQuote(id: 'quote-fase3').copyWith(
          revision: 2,
          responsibleName: 'Marcelo PP',
          paymentTerms: '50% na assinatura',
          revisionChanges: [
            QuoteRevisionChange(
              id: 'change-1',
              kind: QuoteRevisionChangeKind.itemQuantityChanged,
              description: 'Quantidade de Caixa de som alterada de 1 para 2',
              fieldName: 'quantity',
              beforeValue: '1',
              afterValue: '2',
              changedAt: DateTime(2026, 7, 15, 9, 0),
            ),
          ],
        );

        await repository.insert(quote);

        var loaded = await repository.findById('quote-fase3');
        expect(loaded?.revision, 2);
        expect(loaded?.responsibleName, 'Marcelo PP');
        expect(loaded?.paymentTerms, '50% na assinatura');
        expect(loaded?.revisionChanges, hasLength(1));
        expect(
          loaded?.revisionChanges.single.kind,
          QuoteRevisionChangeKind.itemQuantityChanged,
        );
        expect(loaded?.revisionChanges.single.beforeValue, '1');
        expect(loaded?.revisionChanges.single.afterValue, '2');
        expect(loaded?.revisionChanges.single.reviewed, isFalse);

        final updated = loaded!.copyWith(
          revision: 3,
          paymentTerms: '50% na assinatura, 50% no dia do evento',
          revisionChanges: [
            ...loaded.revisionChanges,
            QuoteRevisionChange(
              id: 'change-2',
              kind: QuoteRevisionChangeKind.paymentTermsChanged,
              description: 'Condições comerciais alteradas após aprovação',
              fieldName: 'payment_terms',
              beforeValue: '50% na assinatura',
              afterValue: '50% na assinatura, 50% no dia do evento',
              changedAt: DateTime(2026, 7, 16, 9, 0),
              reviewed: true,
              reviewedAt: DateTime(2026, 7, 16, 10, 0),
            ),
          ],
        );
        await repository.update(updated);

        loaded = await repository.findById('quote-fase3');
        expect(loaded?.revision, 3);
        expect(loaded?.paymentTerms, '50% na assinatura, 50% no dia do evento');
        expect(loaded?.revisionChanges, hasLength(2));
        expect(loaded?.revisionChanges.map((c) => c.id).toList(), [
          'change-1',
          'change-2',
        ]);
        expect(loaded?.revisionChanges.last.reviewed, isTrue);
        expect(
          loaded?.revisionChanges.last.reviewedAt,
          DateTime(2026, 7, 16, 10, 0),
        );
      },
    );

    group('delete (D0 — exclusão segura)', () {
      Future<void> insertContract(String id, String quoteId) async {
        await database
            .into(database.contracts)
            .insert(
              ContractsCompanion.insert(
                id: id,
                quoteId: quoteId,
                contractNumber: 'CTR-2026-0001',
                status: 'draft',
                notes: '',
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
      }

      Future<void> insertInvoice(String id, String quoteId) async {
        await database
            .into(database.invoices)
            .insert(
              InvoicesCompanion.insert(
                id: id,
                quoteId: quoteId,
                invoiceNumber: 'NF-2026-0001',
                type: 'service',
                status: 'draft',
                subtotalCents: 10000,
                taxCents: 0,
                discountCents: 0,
                totalCents: 10000,
                notes: '',
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
      }

      Future<void> insertOperationalLot(String id, String quoteId) async {
        await database
            .into(database.operationalLots)
            .insert(
              OperationalLotsCompanion.insert(
                id: id,
                quoteId: quoteId,
                number: 'LOT-2026-0001',
                status: 'planned',
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
      }

      Future<void> insertFinancialEntry(String id, String quoteId) async {
        await database
            .into(database.financialCategories)
            .insert(
              FinancialCategoriesCompanion.insert(
                id: 'cat-test',
                name: 'Serviços',
                kind: 'revenue',
                active: true,
                createdAt: 1_700_000_000_000,
              ),
            );
        await database
            .into(database.financialEntries)
            .insert(
              FinancialEntriesCompanion.insert(
                id: id,
                kind: 'revenue',
                description: 'Entrada de teste',
                amountCents: 10000,
                date: '2026-07-13',
                categoryId: 'cat-test',
                status: 'pending',
                quoteId: Value(quoteId),
                createdAt: 1_700_000_000_000,
                updatedAt: 1_700_000_000_000,
              ),
            );
      }

      test('exclusão permitida remove o orçamento e todo o grafo', () async {
        final inserted = await repository.insert(_buildQuote(id: 'quote-del'));
        expect(inserted.number, 'ORC-2026-0001');

        final result = await repository.delete('quote-del');

        expect(result.isDeleted, isTrue);
        expect(await repository.findById('quote-del'), isNull);
        expect(await database.select(database.quotes).get(), isEmpty);
        expect(await database.select(database.quoteLineItems).get(), isEmpty);
        expect(
          await database.select(database.quoteClientSnapshots).get(),
          isEmpty,
        );
        expect(
          await database.select(database.quoteEventSnapshots).get(),
          isEmpty,
        );
        expect(
          await database.select(database.quoteStatusHistory).get(),
          isEmpty,
        );

        // O número sequencial não retrocede (auditoria) e é reutilizável
        // apenas como próximo valor.
        final sequence = await (database.select(
          database.quoteNumberSequences,
        )..where((row) => row.year.equals(2026))).getSingle();
        expect(sequence.lastSequence, 1);

        final next = await repository.insert(
          _buildQuote(id: 'quote-after-del'),
        );
        expect(next.number, 'ORC-2026-0002');
      });

      test('exclusão de orçamento inexistente → notFound', () async {
        final result = await repository.delete('ghost');

        expect(result.status, QuoteDeletionStatus.notFound);
        expect(result.isDeleted, isFalse);
      });

      test(
        'exclusão bloqueada quando há contrato vinculado (RESTRICT)',
        () async {
          await repository.insert(_buildQuote(id: 'quote-contract'));
          await insertContract('contract-1', 'quote-contract');

          final result = await repository.delete('quote-contract');

          expect(result.status, QuoteDeletionStatus.blocked);
          expect(result.blockReasons, [QuoteDeletionBlockReason.contracts]);
          expect(await repository.findById('quote-contract'), isNotNull);
        },
      );

      test(
        'exclusão bloqueada quando há fatura vinculada (RESTRICT)',
        () async {
          await repository.insert(_buildQuote(id: 'quote-invoice'));
          await insertInvoice('invoice-1', 'quote-invoice');

          final result = await repository.delete('quote-invoice');

          expect(result.status, QuoteDeletionStatus.blocked);
          expect(result.blockReasons, [QuoteDeletionBlockReason.invoices]);
          expect(await repository.findById('quote-invoice'), isNotNull);
        },
      );

      test(
        'exclusão bloqueada quando há lote operacional (RESTRICT)',
        () async {
          await repository.insert(_buildQuote(id: 'quote-lot'));
          await insertOperationalLot('lot-1', 'quote-lot');

          final result = await repository.delete('quote-lot');

          expect(result.status, QuoteDeletionStatus.blocked);
          expect(result.blockReasons, [
            QuoteDeletionBlockReason.operationalLots,
          ]);
          expect(await repository.findById('quote-lot'), isNotNull);
        },
      );

      test(
        'exclusão bloqueada quando há lançamento financeiro (regra D0)',
        () async {
          await repository.insert(_buildQuote(id: 'quote-fin'));
          await insertFinancialEntry('fin-1', 'quote-fin');

          final result = await repository.delete('quote-fin');

          expect(result.status, QuoteDeletionStatus.blocked);
          expect(result.blockReasons, [
            QuoteDeletionBlockReason.financialEntries,
          ]);
          expect(await repository.findById('quote-fin'), isNotNull);
          // O lançamento permanece íntegro.
          expect(
            await database.select(database.financialEntries).get(),
            hasLength(1),
          );
        },
      );

      test('exclusão bloqueada acumula todos os vínculos existentes', () async {
        await repository.insert(_buildQuote(id: 'quote-multi'));
        await insertContract('contract-1', 'quote-multi');
        await insertOperationalLot('lot-1', 'quote-multi');

        final result = await repository.delete('quote-multi');

        expect(result.status, QuoteDeletionStatus.blocked);
        expect(result.blockReasons, [
          QuoteDeletionBlockReason.contracts,
          QuoteDeletionBlockReason.operationalLots,
        ]);
      });
    });

    group('revisão dos dados do evento (CP-D1)', () {
      test(
        'evento revisado é persistido mantendo approved e sem incrementar revision',
        () async {
          final inserted = await repository.insert(
            _buildQuote(
              id: 'quote-rev',
              status: QuoteStatus.approved,
              eventSnapshot: const QuoteEventSnapshot(
                name: 'Festa de 15 anos',
                guestCount: 100,
                honoreeName: 'Ana',
              ),
            ).copyWith(
              revision: 1,
              approvedAt: DateTime(2026, 9, 10, 14, 0),
            ),
          );

          final service = QuoteEventRevisionService(
            clock: () => DateTime(2026, 9, 22, 23, 0),
            idGenerator: () => 'change-event-1',
          );

          final proposed = inserted.copyWith(
            eventSnapshot: inserted.eventSnapshot.copyWith(
              honoreeName: 'Ana Beatriz',
            ),
          );

          final result = service.revise(
            current: inserted,
            proposed: proposed,
          );
          expect(result.status, QuoteEventRevisionStatus.success);

          await repository.update(result.quote!);

          final reloaded = await repository.findById('quote-rev');
          expect(reloaded, isNotNull);
          expect(reloaded!.eventSnapshot.honoreeName, 'Ana Beatriz');
          expect(reloaded.eventSnapshot.name, 'Festa de 15 anos');
          expect(reloaded.status, QuoteStatus.approved);
          expect(reloaded.revision, 1);
          expect(reloaded.approvedAt, DateTime(2026, 9, 10, 14, 0));

          expect(reloaded.revisionChanges, hasLength(1));
          final change = reloaded.revisionChanges.single;
          expect(change.id, 'change-event-1');
          expect(change.kind, QuoteRevisionChangeKind.eventDataChanged);
          expect(change.fieldName, 'honoreeName');
          expect(change.beforeValue, 'Ana');
          expect(change.afterValue, 'Ana Beatriz');
          expect(change.reviewed, isFalse);
        },
      );

      test('histórico anterior é preservado ao revisar os dados do evento',
          () async {
        final inserted = await repository.insert(
          _buildQuote(
            id: 'quote-rev-hist',
            status: QuoteStatus.approved,
            eventSnapshot: const QuoteEventSnapshot(honoreeName: 'Ana'),
          ).copyWith(
            revision: 2,
            approvedAt: DateTime(2026, 9, 10, 14, 0),
            revisionChanges: [
              QuoteRevisionChange(
                id: 'change-old',
                kind: QuoteRevisionChangeKind.discountChanged,
                description: 'Desconto alterado',
                changedAt: DateTime(2026, 9, 12, 10, 0),
              ),
            ],
          ),
        );

        final service = QuoteEventRevisionService(
          clock: () => DateTime(2026, 9, 22, 23, 0),
          idGenerator: () => 'change-event-2',
        );

        final result = service.revise(
          current: inserted,
          proposed: inserted.copyWith(
            eventSnapshot: inserted.eventSnapshot.copyWith(
              honoreeName: 'Beatriz',
            ),
          ),
        );

        await repository.update(result.quote!);

        final reloaded = await repository.findById('quote-rev-hist');
        expect(reloaded!.revisionChanges, hasLength(2));
        // A ordem persistida segue `sortOrder`, e o registro novo entra no fim.
        expect(reloaded.revisionChanges.first.id, 'change-old');
        expect(
          reloaded.revisionChanges.first.kind,
          QuoteRevisionChangeKind.discountChanged,
        );
        expect(
          reloaded.revisionChanges.last.kind,
          QuoteRevisionChangeKind.eventDataChanged,
        );
      });
    });
  });
}
