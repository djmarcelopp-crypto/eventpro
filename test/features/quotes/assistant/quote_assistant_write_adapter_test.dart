import 'package:eventpro/features/assistant/domain/write/assistant_write_transaction.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_context.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_mode.dart';
import 'package:eventpro/features/assistant/models/assistant_execution_token.dart';
import 'package:eventpro/features/assistant/models/assistant_integration_mode.dart';
import 'package:eventpro/features/assistant/models/assistant_write_capability.dart';
import 'package:eventpro/features/assistant/models/assistant_write_entity_state.dart';
import 'package:eventpro/features/assistant/models/assistant_write_failure_code.dart';
import 'package:eventpro/features/assistant/models/assistant_write_idempotency_key.dart';
import 'package:eventpro/features/assistant/models/assistant_write_idempotency_status.dart';
import 'package:eventpro/features/assistant/models/assistant_write_operation.dart';
import 'package:eventpro/features/assistant/models/assistant_write_payload.dart';
import 'package:eventpro/features/assistant/models/assistant_write_request.dart';
import 'package:eventpro/features/assistant/models/assistant_write_target.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_write_adapter.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/pdf/utils/quote_pdf_eligibility.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_quote_repository.dart';

/// Test double for [AssistantQuoteCompanySnapshotPort].
///
/// Records every capture/rollback so the tests can prove the adapter releases
/// the logo asset exactly when it should.
class _FakeIssuerPort implements AssistantQuoteCompanySnapshotPort {
  _FakeIssuerPort({
    this.snapshot,
    this.copiedLogoReference,
    this.error,
  });

  QuoteCompanySnapshot? snapshot;
  String? copiedLogoReference;
  Object? error;

  int captureCalls = 0;
  final List<QuoteNewDraftCompanySnapshotResult?> rollbacks = [];

  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    captureCalls++;
    final failure = error;
    if (failure != null) {
      throw failure;
    }
    return QuoteNewDraftCompanySnapshotResult(
      snapshot: snapshot,
      copiedLogoReference: copiedLogoReference,
    );
  }

  @override
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) async {
    rollbacks.add(captured);
  }
}

void main() {
  group('AI-006 CP-B QuoteAssistantWriteAdapter', () {
    final now = DateTime(2026, 7, 19, 12);
    late FakeQuoteRepository repository;
    late QuoteDraftCreationService service;
    late QuoteAssistantWriteAdapter adapter;

    setUp(() {
      repository = FakeQuoteRepository();
      service = QuoteDraftCreationService(repository, clock: () => now);
      adapter = QuoteAssistantWriteAdapter(service);
    });

    AssistantWriteTransaction tx({
      AssistantWriteOperation operation = AssistantWriteOperation.create,
      AssistantWriteTarget target = AssistantWriteTarget.quote,
      AssistantWriteEntityState state = AssistantWriteEntityState.draft,
      String key = 'idem-quote-1',
      String client = 'Maria',
      String item = 'Som',
    }) {
      final payload = AssistantWritePayload(
        operation: operation,
        target: target,
        requestedState: state,
        clientDisplayName: client,
        lineItemName: item,
        lineItemUnitPriceCents: '150000',
      );
      return AssistantWriteTransaction(
        id: 'tx-1',
        request: AssistantWriteRequest(
          id: 'wr-1',
          requestId: 'req-1',
          operation: operation,
          target: target,
          capability: AssistantWriteCapability.createQuote,
          idempotencyKey: AssistantWriteIdempotencyKey(key),
          requestedState: state,
        ),
        payload: payload,
        context: AssistantExecutionContext(
          requestId: 'req-1',
          token: const AssistantExecutionToken('tok-1'),
          mode: AssistantExecutionMode.production,
          integrationMode: AssistantIntegrationMode.none,
          timestamp: now,
        ),
        idempotencyKey: AssistantWriteIdempotencyKey(key),
      );
    }

    test('traduz payload e força Draft', () async {
      final result = await adapter.execute(tx());
      expect(result.executed, isTrue);
      expect(result.mutatedErp, isTrue);
      expect(result.resultingState, AssistantWriteEntityState.draft);
      expect(result.draftId, startsWith('asst-quote-'));
      expect(result.draftNumber, startsWith('ORC-'));
      final stored = await repository.findById(result.draftId!);
      expect(stored!.status, QuoteStatus.draft);
      expect(stored.clientSnapshot.displayName, 'Maria');
    });

    test('sucesso e erro do serviço', () async {
      expect((await adapter.execute(tx())).executed, isTrue);
      repository.shouldFailOnNextOperation = true;
      final failed = await adapter.execute(tx(key: 'idem-other'));
      expect(failed.executed, isFalse);
      expect(failed.failure?.code, AssistantWriteFailureCode.serviceFailure);
      expect(failed.rollbackSucceeded, isTrue);
    });

    test('nenhuma chamada quando target/operação inválidos', () async {
      final before = (await repository.listAll()).length;
      final event = await adapter.execute(
        tx(target: AssistantWriteTarget.event),
      );
      final update = await adapter.execute(
        tx(operation: AssistantWriteOperation.update),
      );
      expect(event.executed, isFalse);
      expect(update.executed, isFalse);
      expect((await repository.listAll()).length, before);
      expect(event.failure?.code, AssistantWriteFailureCode.unsupportedTarget);
    });

    test('idempotência por chave — um único Draft', () async {
      final first = await adapter.execute(tx());
      final second = await adapter.execute(tx());
      expect(first.draftId, second.draftId);
      expect(
        second.idempotencyStatus,
        AssistantWriteIdempotencyStatus.replayed,
      );
      expect(second.mutatedErp, isFalse);
      expect((await repository.listAll()).length, 1);
    });
  });

  group('snapshot da empresa emissora (correção ORC-2026-0009)', () {
    final now = DateTime(2026, 10, 11, 12);
    final snapshot = QuoteCompanySnapshot(
      identification: const QuoteCompanyIdentification(
        tradeName: 'MARCELO PP FESTAS & EVENTOS',
        cnpjDigits: '06094656000105',
      ),
      contact: const QuoteCompanyContact(),
      address: const QuoteCompanyAddress(),
      captureStatus: QuoteCompanyCaptureStatus.configured,
      capturedAt: now,
    );

    AssistantWriteTransaction tx({
      String key = 'idem-snapshot-1',
      String client = 'Maria',
      String clientType = 'individual',
    }) {
      final payload = AssistantWritePayload(
        operation: AssistantWriteOperation.create,
        target: AssistantWriteTarget.quote,
        requestedState: AssistantWriteEntityState.draft,
        clientDisplayName: client,
        clientType: clientType,
        lineItemName: 'Som',
        lineItemUnitPriceCents: '150000',
      );
      return AssistantWriteTransaction(
        id: 'tx-1',
        request: AssistantWriteRequest(
          id: 'wr-1',
          requestId: 'req-1',
          operation: AssistantWriteOperation.create,
          target: AssistantWriteTarget.quote,
          capability: AssistantWriteCapability.createQuote,
          idempotencyKey: AssistantWriteIdempotencyKey(key),
          requestedState: AssistantWriteEntityState.draft,
        ),
        payload: payload,
        context: AssistantExecutionContext(
          requestId: 'req-1',
          token: const AssistantExecutionToken('tok-1'),
          mode: AssistantExecutionMode.production,
          integrationMode: AssistantIntegrationMode.none,
          timestamp: now,
        ),
        idempotencyKey: AssistantWriteIdempotencyKey(key),
      );
    }

    ({FakeQuoteRepository repository, _FakeIssuerPort port, QuoteAssistantWriteAdapter adapter})
        buildAdapter(_FakeIssuerPort port) {
      final repository = FakeQuoteRepository();
      final adapter = QuoteAssistantWriteAdapter(
        QuoteDraftCreationService(repository, clock: () => now),
        companySnapshotPort: port,
      );
      return (repository: repository, port: port, adapter: adapter);
    }

    test('port anexa o snapshot — rascunho fica elegível para PDF', () async {
      final port = _FakeIssuerPort(snapshot: snapshot);
      final setup = buildAdapter(port);

      final result = await setup.adapter.execute(tx());

      expect(result.executed, isTrue);
      expect(port.captureCalls, 1);
      expect(port.rollbacks, isEmpty);

      final stored = await setup.repository.findById(result.draftId!);
      expect(stored!.companySnapshot, isNotNull);
      expect(
        stored.companySnapshot!.identification.tradeName,
        'MARCELO PP FESTAS & EVENTOS',
      );
      expect(
        QuotePdfEligibility.evaluate(stored),
        isA<QuotePdfEligibilityAllowed>(),
      );
    });

    test('sem perfil de empresa: cria o Draft, mas avisa que o PDF segue '
        'bloqueado (nada é afirmado como completo)', () async {
      final port = _FakeIssuerPort(snapshot: null);
      final setup = buildAdapter(port);

      final result = await setup.adapter.execute(tx(key: 'idem-snapshot-2'));

      expect(result.executed, isTrue);
      expect(
        result.warnings,
        contains(QuoteAssistantWriteAdapter.missingIssuerWarning),
      );

      final stored = await setup.repository.findById(result.draftId!);
      expect(stored!.companySnapshot, isNull);
      expect(
        QuotePdfEligibility.evaluate(stored),
        isA<QuotePdfEligibilityBlocked>(),
      );
    });

    test('snapshot congelado não emite o aviso de emissor ausente', () async {
      final setup = buildAdapter(_FakeIssuerPort(snapshot: snapshot));

      final result = await setup.adapter.execute(tx(key: 'idem-snapshot-warn'));

      expect(
        result.warnings,
        isNot(contains(QuoteAssistantWriteAdapter.missingIssuerWarning)),
      );
    });

    test('sem port configurado o comportamento é o legado: Draft sem emissor '
        'e com aviso explícito', () async {
      final repository = FakeQuoteRepository();
      final adapter = QuoteAssistantWriteAdapter(
        QuoteDraftCreationService(repository, clock: () => now),
      );

      final result = await adapter.execute(tx(key: 'idem-snapshot-3'));

      expect(result.executed, isTrue);
      expect(
        result.warnings,
        contains(QuoteAssistantWriteAdapter.missingIssuerWarning),
      );
      final stored = await repository.findById(result.draftId!);
      expect(stored!.companySnapshot, isNull);
    });

    test('no replay, o aviso reflete o emissor PERSISTIDO — um rascunho já '
        'congelado não ganha aviso só porque o perfil sumiu depois', () async {
      const key = 'idem-snapshot-replay';
      final existingId = AssistantWriteIdempotencyKey(key).derivedDraftId;
      final repository = FakeQuoteRepository(
        initialQuotes: [
          Quote(
            id: existingId,
            number: 'ORC-2026-0042',
            status: QuoteStatus.draft,
            clientSnapshot: const QuoteClientSnapshot(
              type: QuoteClientType.individual,
              displayName: 'Maria',
            ),
            eventSnapshot: const QuoteEventSnapshot(),
            items: const [],
            subtotalCents: 0,
            discountCents: 0,
            freightCents: 0,
            totalCents: 0,
            statusHistory: const [],
            companySnapshot: snapshot,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );
      final adapter = QuoteAssistantWriteAdapter(
        QuoteDraftCreationService(repository, clock: () => now),
        // O perfil foi removido depois do rascunho: a captura devolve null.
        companySnapshotPort: _FakeIssuerPort(snapshot: null),
      );

      final result = await adapter.execute(tx(key: key));

      expect(
        result.idempotencyStatus,
        AssistantWriteIdempotencyStatus.replayed,
      );
      expect(
        result.warnings,
        isNot(contains(QuoteAssistantWriteAdapter.missingIssuerWarning)),
      );
      expect(await repository.listAll(), hasLength(1));
    });

    test('falha da captura impede criar um rascunho sem PDF', () async {
      final port = _FakeIssuerPort(error: Exception('perfil indisponível'));
      final setup = buildAdapter(port);

      final result = await setup.adapter.execute(tx(key: 'idem-snapshot-4'));

      expect(result.executed, isFalse);
      expect(result.failure?.code, AssistantWriteFailureCode.serviceFailure);
      expect(await setup.repository.listAll(), isEmpty);
    });

    test('cliente provisório (sem CPF/CNPJ) continua suportado e recebe o '
        'snapshot da empresa', () async {
      final setup = buildAdapter(_FakeIssuerPort(snapshot: snapshot));

      final result = await setup.adapter.execute(
        tx(key: 'idem-provisorio', client: 'Cliente Homologação'),
      );

      final stored = await setup.repository.findById(result.draftId!);
      expect(stored!.clientSnapshot.type, QuoteClientType.individual);
      expect(stored.clientSnapshot.displayName, 'Cliente Homologação');
      expect(stored.clientSnapshot.document, isNull);
      expect(stored.companySnapshot, isNotNull);
    });

    test('falha de persistência devolve a logo copiada (sem asset órfão)',
        () async {
      final port = _FakeIssuerPort(
        snapshot: snapshot,
        copiedLogoReference: 'quotes/company-assets/asst-quote-x_1.png',
      );
      final setup = buildAdapter(port);
      setup.repository.shouldFailOnNextOperation = true;

      final result = await setup.adapter.execute(tx(key: 'idem-snapshot-5'));

      expect(result.executed, isFalse);
      expect(port.rollbacks, hasLength(1));
      expect(
        port.rollbacks.single!.copiedLogoReference,
        'quotes/company-assets/asst-quote-x_1.png',
      );
      expect(await setup.repository.listAll(), isEmpty);
    });

    test('replay idempotente preserva o emissor original e não deixa logo '
        'duplicada', () async {
      final port = _FakeIssuerPort(
        snapshot: snapshot,
        copiedLogoReference: 'quotes/company-assets/asst-quote-x_1.png',
      );
      final setup = buildAdapter(port);

      final first = await setup.adapter.execute(tx(key: 'idem-snapshot-6'));
      final second = await setup.adapter.execute(tx(key: 'idem-snapshot-6'));

      expect(first.draftId, second.draftId);
      expect(
        second.idempotencyStatus,
        AssistantWriteIdempotencyStatus.replayed,
      );
      expect(
        port.rollbacks,
        hasLength(1),
        reason: 'apenas a segunda captura (replay) é descartada',
      );

      final stored = await setup.repository.findById(first.draftId!);
      expect(
        stored!.companySnapshot!.identification.tradeName,
        'MARCELO PP FESTAS & EVENTOS',
      );
      expect(await setup.repository.listAll(), hasLength(1));
    });

    test('replay que cai na MESMA referência de logo não libera a cópia — '
        'senão o rascunho que permaneceu perderia a logo', () async {
      const key = 'idem-snapshot-replay-same-logo';
      const logoReference = 'quotes/company-assets/asst-quote-y_1.png';
      final existingId = AssistantWriteIdempotencyKey(key).derivedDraftId;
      final frozenSnapshot = QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'MARCELO PP FESTAS & EVENTOS',
          cnpjDigits: '06094656000105',
        ),
        contact: const QuoteCompanyContact(),
        address: const QuoteCompanyAddress(),
        logoReference: logoReference,
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: now,
      );
      final repository = FakeQuoteRepository(
        initialQuotes: [
          Quote(
            id: existingId,
            number: 'ORC-2026-0043',
            status: QuoteStatus.draft,
            clientSnapshot: const QuoteClientSnapshot(
              type: QuoteClientType.individual,
              displayName: 'Maria',
            ),
            eventSnapshot: const QuoteEventSnapshot(),
            items: const [],
            subtotalCents: 0,
            discountCents: 0,
            freightCents: 0,
            totalCents: 0,
            statusHistory: const [],
            companySnapshot: frozenSnapshot,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );
      final port = _FakeIssuerPort(
        snapshot: frozenSnapshot,
        copiedLogoReference: logoReference,
      );
      final adapter = QuoteAssistantWriteAdapter(
        QuoteDraftCreationService(repository, clock: () => now),
        companySnapshotPort: port,
      );

      final result = await adapter.execute(tx(key: key));

      expect(
        result.idempotencyStatus,
        AssistantWriteIdempotencyStatus.replayed,
      );
      expect(
        port.rollbacks,
        isEmpty,
        reason: 'a cópia da tentativa repetida é a logo do rascunho mantido',
      );
      expect(await repository.listAll(), hasLength(1));
    });
  });
}
