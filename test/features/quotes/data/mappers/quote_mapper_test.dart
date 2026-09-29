import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/quotes/data/mappers/quote_mapper.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_package_component_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_pix_key_type.dart';
import 'package:eventpro/features/quotes/models/quote_revision_change.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/models/quote_status_history_entry.dart';
import 'package:flutter_test/flutter_test.dart';

Quote _buildQuote({
  List<QuoteLineItem>? items,
  QuoteCompanySnapshot? companySnapshot,
  DateTime? validUntil,
  DateTime? approvedAt,
  QuoteEventSnapshot? eventSnapshot,
  String? guarantees,
}) {
  return Quote(
    id: 'quote-1',
    number: 'IGNORED',
    status: QuoteStatus.draft,
    clientSnapshot: const QuoteClientSnapshot(
      sourceClientId: 'client-1',
      type: QuoteClientType.individual,
      displayName: 'Maria Silva',
      phone: '67999998888',
    ),
    eventSnapshot:
        eventSnapshot ??
        const QuoteEventSnapshot(
          name: 'Casamento',
          date: null,
          guestCount: 100,
        ),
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
        changedAt: DateTime(2026, 7, 13, 10, 0),
      ),
    ],
    validUntil: validUntil,
    notes: 'Nota pública',
    internalNotes: 'Nota interna',
    guarantees: guarantees,
    companySnapshot: companySnapshot,
    createdAt: DateTime(2026, 7, 13, 10, 0),
    updatedAt: DateTime(2026, 7, 13, 10, 0),
    approvedAt: approvedAt,
  );
}

QuoteCompanySnapshot _fullCompanySnapshot() {
  return QuoteCompanySnapshot(
    identification: const QuoteCompanyIdentification(
      tradeName: 'DJ Marcelo PP',
      legalName: 'Marcelo PP Festas LTDA',
      cnpjDigits: '11222333000181',
      stateRegistration: '123456',
    ),
    contact: const QuoteCompanyContact(
      phoneDigits: '67999990000',
      whatsAppDigits: '67988887777',
      email: 'contato@djmarcelo.com',
      instagram: '@djmarcelo',
      website: 'djmarcelo.com',
    ),
    address: const QuoteCompanyAddress(
      postalCode: '79002010',
      street: 'Rua Example',
      number: '100',
      complement: 'Sala 1',
      neighborhood: 'Centro',
      city: 'Campo Grande',
      state: 'MS',
    ),
    legalRepresentative: const QuoteCompanyLegalRepresentative(
      fullName: 'Marcelo PP',
      cpfDigits: '52998224725',
      role: 'Sócio',
    ),
    payment: const QuoteCompanyPayment(
      pixKeyType: QuotePixKeyType.email,
      pixKey: 'pix@djmarcelo.com',
      beneficiaryName: 'DJ Marcelo PP',
      paymentTerms: '50% na assinatura',
    ),
    logoReference: 'quotes/company-assets/logo.png',
    captureStatus: QuoteCompanyCaptureStatus.configured,
    capturedAt: DateTime(2026, 7, 13, 9, 0),
  );
}

void main() {
  group('QuoteMapper', () {
    test('toQuoteCompanion converte campos escalares e datas civis', () {
      final quote = _buildQuote(validUntil: DateTime(2026, 8, 1));

      final companion = QuoteMapper.toQuoteCompanion(quote);

      expect(companion.id.value, 'quote-1');
      expect(companion.status.value, 'draft');
      expect(companion.subtotalCents.value, 30000);
      expect(companion.validUntil.value, '2026-08-01');
      expect(companion.notes.value, 'Nota pública');
      expect(companion.internalNotes.value, 'Nota interna');
      expect(companion.approvedAt.value, isNull);
    });

    test('toQuoteCompanion converte approvedAt quando presente', () {
      final quote = _buildQuote(approvedAt: DateTime(2026, 7, 14, 8, 0));
      final companion = QuoteMapper.toQuoteCompanion(quote);

      expect(
        companion.approvedAt.value,
        DateTime(2026, 7, 14, 8, 0).toUtc().millisecondsSinceEpoch,
      );
    });

    test('toClientSnapshotCompanion converte campos do cliente', () {
      final companion = QuoteMapper.toClientSnapshotCompanion(_buildQuote());

      expect(companion.quoteId.value, 'quote-1');
      expect(companion.sourceClientId.value, 'client-1');
      expect(companion.type.value, 'individual');
      expect(companion.displayName.value, 'Maria Silva');
      expect(companion.phoneDigits.value, '67999998888');
    });

    test('toEventSnapshotCompanion converte campos do evento', () {
      final companion = QuoteMapper.toEventSnapshotCompanion(_buildQuote());

      expect(companion.quoteId.value, 'quote-1');
      expect(companion.name.value, 'Casamento');
      expect(companion.guestCount.value, 100);
      expect(companion.eventDate.value, isNull);
    });

    test('toEventSnapshotCompanion persiste o honoreeName', () {
      final companion = QuoteMapper.toEventSnapshotCompanion(
        _buildQuote(
          eventSnapshot: const QuoteEventSnapshot(
            name: '15 Anos',
            guestCount: 200,
            honoreeName: 'Maria Vitória',
          ),
        ),
      );

      expect(companion.honoreeName.value, 'Maria Vitória');
    });

    test('toEventSnapshotCompanion grava null quando não há homenageado', () {
      final companion = QuoteMapper.toEventSnapshotCompanion(_buildQuote());

      expect(companion.honoreeName.value, isNull);
    });

    // CP-1 (v34) — data final do evento e garantias.
    test('toEventSnapshotCompanion persiste a data final do evento', () {
      final companion = QuoteMapper.toEventSnapshotCompanion(
        _buildQuote(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Casamento',
            date: DateTime(2026, 11, 7),
            endDate: DateTime(2026, 11, 8),
          ),
        ),
      );

      expect(companion.eventDate.value, '2026-11-07');
      expect(companion.eventEndDate.value, '2026-11-08');
    });

    test('toEventSnapshotCompanion grava null quando o evento é de um dia', () {
      final companion = QuoteMapper.toEventSnapshotCompanion(
        _buildQuote(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Corporativo',
            date: DateTime(2026, 11, 7),
          ),
        ),
      );

      expect(companion.eventDate.value, '2026-11-07');
      expect(
        companion.eventEndDate.value,
        isNull,
        reason:
            'orçamento de um único dia grava exatamente como antes da v34',
      );
    });

    test('toQuoteCompanion persiste as garantias', () {
      final companion = QuoteMapper.toQuoteCompanion(
        _buildQuote(guarantees: 'Equipe técnica dedicada.\nSeguro incluso.'),
      );

      expect(
        companion.guarantees.value,
        'Equipe técnica dedicada.\nSeguro incluso.',
      );
    });

    test('toQuoteCompanion grava null quando não há garantias próprias', () {
      final companion = QuoteMapper.toQuoteCompanion(_buildQuote());

      expect(
        companion.guarantees.value,
        isNull,
        reason: 'o PDF cai nos cards padrão, como antes da v34',
      );
    });

    test('toCompanySnapshotCompanion retorna null quando snapshot é null', () {
      expect(QuoteMapper.toCompanySnapshotCompanion(_buildQuote()), isNull);
    });

    test(
      'toCompanySnapshotCompanion converte snapshot completo com representante e pagamento',
      () {
        final quote = _buildQuote(companySnapshot: _fullCompanySnapshot());
        final companion = QuoteMapper.toCompanySnapshotCompanion(quote)!;

        expect(companion.quoteId.value, 'quote-1');
        expect(companion.identTradeName.value, 'DJ Marcelo PP');
        expect(companion.identCnpjDigits.value, '11222333000181');
        expect(companion.contactEmail.value, 'contato@djmarcelo.com');
        expect(companion.addrCity.value, 'Campo Grande');
        expect(companion.repFullName.value, 'Marcelo PP');
        expect(companion.repCpfDigits.value, '52998224725');
        expect(companion.payPixKeyType.value, 'email');
        expect(companion.payPixKey.value, 'pix@djmarcelo.com');
        expect(companion.captureStatus.value, 'configured');
      },
    );

    test('generateLineItemIds gera a quantidade solicitada de ids únicos', () {
      final ids = QuoteMapper.generateLineItemIds(3);

      expect(ids, hasLength(3));
      expect(ids.toSet(), hasLength(3));
    });

    test(
      'toLineItemCompanions preserva sortOrder e vincula aos ids gerados',
      () {
        final quote = _buildQuote(
          items: [
            QuoteLineItem(
              name: 'Item A',
              unit: 'un',
              quantity: 1,
              unitPriceCents: 1000,
              lineTotalCents: 1000,
            ),
            QuoteLineItem(
              name: 'Item B',
              unit: 'un',
              quantity: 2,
              unitPriceCents: 2000,
              lineTotalCents: 4000,
            ),
          ],
        );
        final ids = QuoteMapper.generateLineItemIds(quote.items.length);

        final companions = QuoteMapper.toLineItemCompanions(quote, ids);

        expect(companions, hasLength(2));
        expect(companions[0].id.value, ids[0]);
        expect(companions[0].sortOrder.value, 0);
        expect(companions[0].name.value, 'Item A');
        expect(companions[1].id.value, ids[1]);
        expect(companions[1].sortOrder.value, 1);
        expect(companions[1].name.value, 'Item B');
      },
    );

    test(
      'toPackageComponentCompanions só gera linhas para itens de pacote e vincula lineItemId correto',
      () {
        final quote = _buildQuote(
          items: [
            QuoteLineItem(
              name: 'Item simples',
              unit: 'un',
              quantity: 1,
              unitPriceCents: 1000,
              lineTotalCents: 1000,
            ),
            QuoteLineItem(
              name: 'Pacote',
              unit: 'pacote',
              quantity: 1,
              unitPriceCents: 5000,
              lineTotalCents: 5000,
              packageComponents: const [
                QuotePackageComponentSnapshot(
                  catalogItemId: 'component-1',
                  name: 'Caixa',
                  unit: 'un',
                  typeLabel: 'Equipamento',
                  categoryLabel: 'Som',
                  quantityPerPackage: 2,
                ),
              ],
            ),
          ],
        );
        final ids = QuoteMapper.generateLineItemIds(quote.items.length);

        final componentCompanions = QuoteMapper.toPackageComponentCompanions(
          quote,
          ids,
        );

        expect(componentCompanions, hasLength(1));
        expect(componentCompanions.single.lineItemId.value, ids[1]);
        expect(componentCompanions.single.catalogItemId.value, 'component-1');
        expect(componentCompanions.single.quantityPerPackage.value, 2);
      },
    );

    test('toStatusHistoryCompanions preserva sortOrder e transições', () {
      final quote = _buildQuote().copyWith(
        statusHistory: [
          QuoteStatusHistoryEntry(
            previousStatus: null,
            newStatus: QuoteStatus.draft,
            changedAt: DateTime(2026, 7, 13),
          ),
          QuoteStatusHistoryEntry(
            previousStatus: QuoteStatus.draft,
            newStatus: QuoteStatus.sent,
            changedAt: DateTime(2026, 7, 14),
          ),
        ],
      );

      final companions = QuoteMapper.toStatusHistoryCompanions(quote);

      expect(companions, hasLength(2));
      expect(companions[0].sortOrder.value, 0);
      expect(companions[0].previousStatus.value, isNull);
      expect(companions[0].newStatus.value, 'draft');
      expect(companions[1].sortOrder.value, 1);
      expect(companions[1].previousStatus.value, 'draft');
      expect(companions[1].newStatus.value, 'sent');
    });

    test('toDomain reconstrói orçamento completo sem companySnapshot', () {
      final quoteRow = QuoteRow(
        id: 'quote-2',
        number: 'ORC-2026-0001',
        status: 'sent',
        subtotalCents: 30000,
        discountCents: 1000,
        freightCents: 500,
        totalCents: 29500,
        validUntil: '2026-08-01',
        notes: 'Nota',
        internalNotes: 'Interna',
        revision: 1,
        createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        updatedAt: DateTime(2026, 7, 14).toUtc().millisecondsSinceEpoch,
        approvedAt: null,
      );
      final clientRow = QuoteClientSnapshotRow(
        quoteId: 'quote-2',
        sourceClientId: 'client-1',
        type: 'individual',
        displayName: 'Maria Silva',
      );
      final eventRow = QuoteEventSnapshotRow(
        quoteId: 'quote-2',
        honoreeName: 'Maria Vitória',
      );
      final lineItemRow = QuoteLineItemRow(
        id: 'line-1',
        quoteId: 'quote-2',
        sortOrder: 0,
        name: 'Caixa de som',
        unit: 'Unidade',
        quantity: 2,
        unitPriceCents: 15000,
        lineTotalCents: 30000,
      );
      final historyRow = QuoteStatusHistoryRow(
        id: 'history-1',
        quoteId: 'quote-2',
        sortOrder: 0,
        previousStatus: 'draft',
        newStatus: 'sent',
        changedAt: DateTime(2026, 7, 14).toUtc().millisecondsSinceEpoch,
      );

      final quote = QuoteMapper.toDomain(
        quote: quoteRow,
        clientSnapshot: clientRow,
        eventSnapshot: eventRow,
        companySnapshot: null,
        lineItems: [lineItemRow],
        packageComponentsByLineItemId: const {},
        statusHistory: [historyRow],
      );

      expect(quote.id, 'quote-2');
      expect(quote.number, 'ORC-2026-0001');
      expect(quote.status, QuoteStatus.sent);
      expect(quote.companySnapshot, isNull);
      expect(quote.validUntil, DateTime(2026, 8, 1));
      expect(quote.items, hasLength(1));
      expect(quote.items.single.packageComponents, isNull);
      expect(quote.statusHistory.single.previousStatus, QuoteStatus.draft);
      expect(quote.eventSnapshot.honoreeName, 'Maria Vitória');
    });

    // CP-1 (v34) — round-trip da data final e das garantias.
    test('toDomain reconstrói a data final do evento e as garantias', () {
      final quoteRow = QuoteRow(
        id: 'quote-v34',
        number: 'ORC-2026-0034',
        status: 'sent',
        subtotalCents: 30000,
        discountCents: 0,
        freightCents: 0,
        totalCents: 30000,
        notes: 'Nota',
        internalNotes: 'Interna',
        guarantees: 'Equipe técnica dedicada.',
        revision: 1,
        createdAt: DateTime(2026, 11, 1).toUtc().millisecondsSinceEpoch,
        updatedAt: DateTime(2026, 11, 1).toUtc().millisecondsSinceEpoch,
        approvedAt: null,
      );
      final clientRow = QuoteClientSnapshotRow(
        quoteId: 'quote-v34',
        sourceClientId: 'client-1',
        type: 'individual',
        displayName: 'Maria Silva',
      );
      final eventRow = QuoteEventSnapshotRow(
        quoteId: 'quote-v34',
        name: 'Casamento',
        eventDate: '2026-11-07',
        eventEndDate: '2026-11-08',
      );

      final quote = QuoteMapper.toDomain(
        quote: quoteRow,
        clientSnapshot: clientRow,
        eventSnapshot: eventRow,
        companySnapshot: null,
        lineItems: const [],
        packageComponentsByLineItemId: const {},
        statusHistory: const [],
      );

      expect(quote.eventSnapshot.date, DateTime(2026, 11, 7));
      expect(quote.eventSnapshot.endDate, DateTime(2026, 11, 8));
      expect(quote.eventSnapshot.isMultiDay, isTrue);
      expect(quote.guarantees, 'Equipe técnica dedicada.');
    });

    test('toDomain trata as colunas v34 nulas como evento de um dia', () {
      // Estado exato de qualquer orçamento gravado antes da v34.
      final quoteRow = QuoteRow(
        id: 'quote-legado',
        number: 'ORC-2026-0001',
        status: 'sent',
        subtotalCents: 30000,
        discountCents: 0,
        freightCents: 0,
        totalCents: 30000,
        notes: '',
        internalNotes: '',
        revision: 1,
        createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        updatedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        approvedAt: null,
      );
      final clientRow = QuoteClientSnapshotRow(
        quoteId: 'quote-legado',
        sourceClientId: 'client-1',
        type: 'individual',
        displayName: 'Maria Silva',
      );
      final eventRow = QuoteEventSnapshotRow(
        quoteId: 'quote-legado',
        name: 'Corporativo',
        eventDate: '2026-11-07',
      );

      final quote = QuoteMapper.toDomain(
        quote: quoteRow,
        clientSnapshot: clientRow,
        eventSnapshot: eventRow,
        companySnapshot: null,
        lineItems: const [],
        packageComponentsByLineItemId: const {},
        statusHistory: const [],
      );

      expect(quote.eventSnapshot.date, DateTime(2026, 11, 7));
      expect(quote.eventSnapshot.endDate, isNull);
      expect(quote.eventSnapshot.isMultiDay, isFalse);
      expect(quote.guarantees, isNull);
    });

    test(
      'toDomain reconstrói companySnapshot completo (representante e pagamento)',
      () {
        final quoteRow = QuoteRow(
          id: 'quote-3',
          number: 'ORC-2026-0002',
          status: 'draft',
          subtotalCents: 0,
          discountCents: 0,
          freightCents: 0,
          totalCents: 0,
          revision: 1,
          createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
          updatedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        );
        final clientRow = QuoteClientSnapshotRow(
          quoteId: 'quote-3',
          type: 'individual',
          displayName: 'Cliente',
        );
        final eventRow = QuoteEventSnapshotRow(quoteId: 'quote-3');
        final companyRow = QuoteCompanySnapshotRow(
          quoteId: 'quote-3',
          captureStatus: 'configured',
          capturedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
          identTradeName: 'DJ Marcelo PP',
          repFullName: 'Marcelo PP',
          repCpfDigits: '52998224725',
          payPixKeyType: 'email',
          payPixKey: 'pix@djmarcelo.com',
        );

        final quote = QuoteMapper.toDomain(
          quote: quoteRow,
          clientSnapshot: clientRow,
          eventSnapshot: eventRow,
          companySnapshot: companyRow,
          lineItems: const [],
          packageComponentsByLineItemId: const {},
          statusHistory: const [],
        );

        expect(quote.companySnapshot, isNotNull);
        expect(
          quote.companySnapshot!.legalRepresentative?.fullName,
          'Marcelo PP',
        );
        expect(
          quote.companySnapshot!.payment?.pixKeyType,
          QuotePixKeyType.email,
        );
      },
    );

    test(
      'toDomain trata legalRepresentative e payment como null quando todos os campos são nulos',
      () {
        final quoteRow = QuoteRow(
          id: 'quote-4',
          number: 'ORC-2026-0003',
          status: 'draft',
          subtotalCents: 0,
          discountCents: 0,
          freightCents: 0,
          totalCents: 0,
          revision: 1,
          createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
          updatedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        );
        final clientRow = QuoteClientSnapshotRow(
          quoteId: 'quote-4',
          type: 'individual',
          displayName: 'Cliente',
        );
        final eventRow = QuoteEventSnapshotRow(quoteId: 'quote-4');
        final companyRow = QuoteCompanySnapshotRow(
          quoteId: 'quote-4',
          captureStatus: 'incomplete',
          capturedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
          identTradeName: 'Empresa',
        );

        final quote = QuoteMapper.toDomain(
          quote: quoteRow,
          clientSnapshot: clientRow,
          eventSnapshot: eventRow,
          companySnapshot: companyRow,
          lineItems: const [],
          packageComponentsByLineItemId: const {},
          statusHistory: const [],
        );

        expect(quote.companySnapshot!.legalRepresentative, isNull);
        expect(quote.companySnapshot!.payment, isNull);
      },
    );

    test('toDomain agrupa componentes de pacote por linha corretamente', () {
      final quoteRow = QuoteRow(
        id: 'quote-5',
        number: 'ORC-2026-0004',
        status: 'draft',
        subtotalCents: 0,
        discountCents: 0,
        freightCents: 0,
        totalCents: 0,
        revision: 1,
        createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
        updatedAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
      );
      final clientRow = QuoteClientSnapshotRow(
        quoteId: 'quote-5',
        type: 'individual',
        displayName: 'Cliente',
      );
      final eventRow = QuoteEventSnapshotRow(quoteId: 'quote-5');
      final lineItemRow = QuoteLineItemRow(
        id: 'line-pkg',
        quoteId: 'quote-5',
        sortOrder: 0,
        name: 'Pacote',
        unit: 'pacote',
        quantity: 1,
        unitPriceCents: 5000,
        lineTotalCents: 5000,
      );
      final componentRow = QuoteLinePackageComponentRow(
        id: 'comp-1',
        lineItemId: 'line-pkg',
        sortOrder: 0,
        name: 'Caixa',
        unit: 'un',
        typeLabel: 'Equipamento',
        categoryLabel: 'Som',
        quantityPerPackage: 2,
      );

      final quote = QuoteMapper.toDomain(
        quote: quoteRow,
        clientSnapshot: clientRow,
        eventSnapshot: eventRow,
        companySnapshot: null,
        lineItems: [lineItemRow],
        packageComponentsByLineItemId: {
          'line-pkg': [componentRow],
        },
        statusHistory: const [],
      );

      expect(quote.items.single.isPackageLine, isTrue);
      expect(quote.items.single.packageComponents, hasLength(1));
      expect(
        quote.items.single.packageComponents!.single.catalogItemId,
        isNull,
      );
      expect(quote.items.single.packageComponents!.single.name, 'Caixa');
    });

    test(
      'toQuoteCompanion persiste revision, responsibleName e paymentTerms',
      () {
        final quote = _buildQuote().copyWith(
          revision: 2,
          responsibleName: 'Marcelo PP',
          paymentTerms: '50% na assinatura, 50% no dia do evento',
        );

        final companion = QuoteMapper.toQuoteCompanion(quote);

        expect(companion.revision.value, 2);
        expect(companion.responsibleName.value, 'Marcelo PP');
        expect(
          companion.paymentTerms.value,
          '50% na assinatura, 50% no dia do evento',
        );
      },
    );

    test('toRevisionChangeCompanions preserva ordem e campos da alteração', () {
      final quote = _buildQuote().copyWith(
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
          QuoteRevisionChange(
            id: 'change-2',
            kind: QuoteRevisionChangeKind.paymentTermsChanged,
            description: 'Condições comerciais alteradas',
            changedAt: DateTime(2026, 7, 15, 10, 0),
            reviewed: true,
            reviewedAt: DateTime(2026, 7, 15, 11, 0),
          ),
        ],
      );

      final companions = QuoteMapper.toRevisionChangeCompanions(quote);

      expect(companions, hasLength(2));
      expect(companions[0].id.value, 'change-1');
      expect(companions[0].quoteId.value, 'quote-1');
      expect(companions[0].sortOrder.value, 0);
      expect(companions[0].kind.value, 'item_quantity_changed');
      expect(companions[0].fieldName.value, 'quantity');
      expect(companions[0].beforeValue.value, '1');
      expect(companions[0].afterValue.value, '2');
      expect(companions[0].reviewed.value, isFalse);
      expect(companions[0].reviewedAt.value, isNull);
      expect(companions[1].id.value, 'change-2');
      expect(companions[1].sortOrder.value, 1);
      expect(companions[1].kind.value, 'payment_terms_changed');
      expect(companions[1].reviewed.value, isTrue);
      expect(
        companions[1].reviewedAt.value,
        DateTime(2026, 7, 15, 11, 0).toUtc().millisecondsSinceEpoch,
      );
    });

    test(
      'toDomain reconstrói revision, responsibleName, paymentTerms e revision changes',
      () {
        final quoteRow = QuoteRow(
          id: 'quote-6',
          number: 'ORC-2026-0005',
          status: 'approved',
          subtotalCents: 30000,
          discountCents: 0,
          freightCents: 0,
          totalCents: 30000,
          revision: 3,
          responsibleName: 'Marcelo PP',
          paymentTerms: '30 dias',
          createdAt: DateTime(2026, 7, 13).toUtc().millisecondsSinceEpoch,
          updatedAt: DateTime(2026, 7, 15).toUtc().millisecondsSinceEpoch,
          approvedAt: DateTime(2026, 7, 14).toUtc().millisecondsSinceEpoch,
        );
        final clientRow = QuoteClientSnapshotRow(
          quoteId: 'quote-6',
          type: 'individual',
          displayName: 'Cliente',
        );
        final eventRow = QuoteEventSnapshotRow(quoteId: 'quote-6');
        final changeRow = QuoteRevisionChangeRow(
          id: 'change-1',
          quoteId: 'quote-6',
          sortOrder: 0,
          kind: 'item_quantity_changed',
          description: 'Quantidade alterada após aprovação',
          fieldName: 'quantity',
          beforeValue: '1',
          afterValue: '2',
          changedAt: DateTime(2026, 7, 15, 9, 0).toUtc().millisecondsSinceEpoch,
          reviewed: false,
          reviewedAt: null,
        );

        final quote = QuoteMapper.toDomain(
          quote: quoteRow,
          clientSnapshot: clientRow,
          eventSnapshot: eventRow,
          companySnapshot: null,
          lineItems: const [],
          packageComponentsByLineItemId: const {},
          statusHistory: const [],
          revisionChanges: [changeRow],
        );

        expect(quote.revision, 3);
        expect(quote.responsibleName, 'Marcelo PP');
        expect(quote.paymentTerms, '30 dias');
        expect(quote.revisionChanges, hasLength(1));
        final change = quote.revisionChanges.single;
        expect(change.id, 'change-1');
        expect(change.kind, QuoteRevisionChangeKind.itemQuantityChanged);
        expect(change.fieldName, 'quantity');
        expect(change.beforeValue, '1');
        expect(change.afterValue, '2');
        expect(change.reviewed, isFalse);
        expect(change.reviewedAt, isNull);
      },
    );

    test(
      'eventDataChanged persiste event_data_changed com fieldName e diff',
      () {
        final quote = _buildQuote().copyWith(
          revisionChanges: [
            QuoteRevisionChange(
              id: 'change-event-1',
              kind: QuoteRevisionChangeKind.eventDataChanged,
              description:
                  'Nome do homenageado alterado de "Ana" para "Beatriz"',
              fieldName: 'honoreeName',
              beforeValue: 'Ana',
              afterValue: 'Beatriz',
              changedAt: DateTime(2026, 9, 22, 23, 0),
            ),
          ],
        );

        final companions = QuoteMapper.toRevisionChangeCompanions(quote);

        expect(companions, hasLength(1));
        expect(companions.single.kind.value, 'event_data_changed');
        expect(companions.single.fieldName.value, 'honoreeName');
        expect(companions.single.beforeValue.value, 'Ana');
        expect(companions.single.afterValue.value, 'Beatriz');
      },
    );

    test('toDomain hidrata event_data_changed de volta no domínio', () {
      final quoteRow = QuoteRow(
        id: 'quote-7',
        number: 'ORC-2026-0006',
        status: 'approved',
        subtotalCents: 30000,
        discountCents: 0,
        freightCents: 0,
        totalCents: 30000,
        revision: 1,
        createdAt: DateTime(2026, 9, 1).toUtc().millisecondsSinceEpoch,
        updatedAt: DateTime(2026, 9, 22).toUtc().millisecondsSinceEpoch,
        approvedAt: DateTime(2026, 9, 10).toUtc().millisecondsSinceEpoch,
      );
      final clientRow = QuoteClientSnapshotRow(
        quoteId: 'quote-7',
        type: 'individual',
        displayName: 'Cliente',
      );
      final eventRow = QuoteEventSnapshotRow(
        quoteId: 'quote-7',
        honoreeName: 'Beatriz',
      );
      final changeRow = QuoteRevisionChangeRow(
        id: 'change-event-1',
        quoteId: 'quote-7',
        sortOrder: 0,
        kind: 'event_data_changed',
        description: 'Nome do homenageado alterado de "Ana" para "Beatriz"',
        fieldName: 'honoreeName',
        beforeValue: 'Ana',
        afterValue: 'Beatriz',
        changedAt: DateTime(2026, 9, 22, 23, 0).toUtc().millisecondsSinceEpoch,
        reviewed: false,
        reviewedAt: null,
      );

      final quote = QuoteMapper.toDomain(
        quote: quoteRow,
        clientSnapshot: clientRow,
        eventSnapshot: eventRow,
        companySnapshot: null,
        lineItems: const [],
        packageComponentsByLineItemId: const {},
        statusHistory: const [],
        revisionChanges: [changeRow],
      );

      expect(quote.revision, 1);
      expect(quote.eventSnapshot.honoreeName, 'Beatriz');
      final change = quote.revisionChanges.single;
      expect(change.kind, QuoteRevisionChangeKind.eventDataChanged);
      expect(change.fieldName, 'honoreeName');
      expect(change.beforeValue, 'Ana');
      expect(change.afterValue, 'Beatriz');
    });
  });
}
