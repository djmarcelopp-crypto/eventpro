/// FASE 3 — `create_quote` end-to-end through the **real** Agent Core.
///
/// Nothing here fakes the brain's plumbing: the real [AgentCoreEngine] runs the
/// Write Guard, the real [AgentToolRouter] dispatches to the real
/// [QuoteCreateWritePort], and the port persists through the real
/// [QuoteDraftCreationService] into a repository that is read back.
///
/// Only two boundaries are scripted, and on purpose:
///
/// * the **reasoner** — a scripted model, so the test is deterministic and does
///   not depend on the remote DJ PRO AI endpoint;
/// * the **issuer snapshot port** — so no file/logo asset is needed.
///
/// Everything the mission asks to be provable is asserted here: a write is never
/// executed without confirmation, success exists only after a verified read-back,
/// failures are never dressed as success, the draft is born PDF-eligible, and
/// repeating the same request does not duplicate the quote.
library;

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_proposal_identity.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_client_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_client_type.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_line_item.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../quotes/fakes/fake_quote_repository.dart';

/// Scripted brain: proposes `create_quote` while no tool result exists, and
/// phrases the outcome once the write result is in the conversation.
class _ScriptedQuoteReasoner implements AgentReasoner {
  _ScriptedQuoteReasoner(this.arguments);

  final Map<String, Object?> arguments;
  int proposals = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final toolMessages = request.messages
        .where((message) => message.role.isTool)
        .toList();
    if (toolMessages.isEmpty) {
      proposals++;
      return AgentReasonerResponse(
        toolCalls: [
          AgentToolCall(
            id: 'call-$proposals',
            name: 'create_quote',
            arguments: arguments,
          ),
        ],
      );
    }
    final last = toolMessages.last;
    return AgentReasonerResponse(
      content: 'Resultado da ferramenta: ${last.name} → ${last.content}',
    );
  }
}

/// Fake issuer port: no logo asset, deterministic outcome.
class _FakeIssuerPort implements AssistantQuoteCompanySnapshotPort {
  _FakeIssuerPort({this.configured = true});

  final bool configured;
  final List<String> capturedFor = [];
  final List<QuoteNewDraftCompanySnapshotResult?> rolledBack = [];

  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    capturedFor.add(quoteId);
    if (!configured) {
      return const QuoteNewDraftCompanySnapshotResult(snapshot: null);
    }
    return QuoteNewDraftCompanySnapshotResult(
      snapshot: QuoteCompanySnapshot(
        identification: const QuoteCompanyIdentification(
          tradeName: 'MARCELO PP FESTAS & EVENTOS',
          cnpjDigits: '06094656000105',
        ),
        contact: const QuoteCompanyContact(),
        address: const QuoteCompanyAddress(),
        captureStatus: QuoteCompanyCaptureStatus.configured,
        capturedAt: timestamp,
      ),
      copiedLogoReference: 'logo-$quoteId.png',
    );
  }

  @override
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) async {
    rolledBack.add(captured);
  }
}

void main() {
  var now = DateTime(2026, 10, 14, 9, 0);
  DateTime clock() => now;

  late FakeQuoteRepository repository;
  late _FakeIssuerPort issuerPort;
  late AgentSession session;

  final payload = <String, Object?>{
    'clientDisplayName': 'Sérgio Gustavo Tanaka',
    'clientType': 'individual',
    'eventName': 'Casamento Tanaka',
    'eventDate': '2026-11-20',
    'items': [
      {
        'name': 'DJ com sonorização',
        'unit': 'un',
        'quantity': 2,
        'unitPriceCents': 80000,
      },
      {
        'name': 'Iluminação cênica',
        'unit': 'un',
        'quantity': 1,
        'unitPriceCents': 190000,
      },
    ],
    'discountCents': 5000,
    'freightCents': 0,
  };

  setUp(() {
    now = DateTime(2026, 10, 14, 9, 0);
    repository = FakeQuoteRepository();
    issuerPort = _FakeIssuerPort();
    session = AgentSession(id: 's-quote');
  });

  AssistantCapabilities capabilities() =>
      AssistantCapabilities.localPlayUi().copyWith(canExecuteCreateQuote: true);

  /// The write surface on its own — used when the assertion is about what the
  /// port *decided* (created / already existed / refused), not about the turn.
  QuoteCreateWritePort buildPort({
    Future<Quote?> Function(String id)? readById,
    Future<List<Quote>> Function()? listAll,
  }) {
    final service = QuoteDraftCreationService(repository, clock: clock);
    return QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: readById ?? repository.findById,
      listAll: listAll ?? repository.listAll,
      companySnapshotPort: issuerPort,
      clock: clock,
    );
  }

  /// A draft that describes exactly [payload], as it would already be persisted
  /// — with an id from an earlier generation, which today's derivation cannot
  /// reproduce (this is the shape of the real `ORC-2026-0009`).
  Quote seededDraft({
    required String id,
    required String number,
    QuoteStatus status = QuoteStatus.draft,
  }) {
    return Quote(
      id: id,
      number: number,
      status: status,
      clientSnapshot: const QuoteClientSnapshot(
        type: QuoteClientType.individual,
        displayName: 'Sérgio Gustavo Tanaka',
      ),
      eventSnapshot: QuoteEventSnapshot(
        name: 'Casamento Tanaka',
        date: DateTime(2026, 11, 20),
      ),
      items: [
        QuoteLineItem(
          name: 'DJ com sonorização',
          unit: 'un',
          quantity: 2,
          unitPriceCents: 80000,
          lineTotalCents: 160000,
        ),
        QuoteLineItem(
          name: 'Iluminação cênica',
          unit: 'un',
          quantity: 1,
          unitPriceCents: 190000,
          lineTotalCents: 190000,
        ),
      ],
      subtotalCents: 350000,
      discountCents: 5000,
      freightCents: 0,
      totalCents: 345000,
      statusHistory: const [],
      createdAt: DateTime(2026, 10, 14),
      updatedAt: DateTime(2026, 10, 14),
    );
  }

  AgentCoreEngine buildEngine({
    Map<String, Object?>? arguments,
    Future<Quote?> Function(String id)? readById,
  }) {
    final service = QuoteDraftCreationService(repository, clock: clock);
    final port = QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: readById ?? repository.findById,
      listAll: repository.listAll,
      companySnapshotPort: issuerPort,
      clock: clock,
    );
    final caps = capabilities();
    return AgentCoreEngine(
      reasoner: _ScriptedQuoteReasoner(arguments ?? payload),
      executor: AgentToolRouter([ModuleWriteAgentTool(port)]),
      tools: const AgentToolRegistry().enabled(capabilities: caps),
      capabilities: caps,
      clock: clock,
    );
  }

  AgentTurn turn(String text, {bool confirmed = false}) =>
      AgentTurn(text: text, session: session, userConfirmed: confirmed);

  group('create_quote — catálogo e capacidade', () {
    test('a ferramenta só é oferecida quando a capacidade está ligada', () {
      final off = const AgentToolRegistry().enabled(
        capabilities: AssistantCapabilities.localPlayUi(),
      );
      expect(off.map((tool) => tool.name), isNot(contains('create_quote')));

      final on = const AgentToolRegistry().enabled(
        capabilities: capabilities(),
      );
      final tool = on.firstWhere((tool) => tool.name == 'create_quote');
      expect(tool.kind, AgentToolKind.write);
      expect(
        PlayToolRegistry.tools
            .firstWhere((entry) => entry.wireName == 'create_quote')
            .module
            .name,
        'quote',
      );
    });
  });

  group('create_quote — Write Guard (confirmação obrigatória)', () {
    test('sem confirmação não grava nada e pede confirmação', () async {
      final engine = buildEngine();

      final result = await engine.run(turn('Cria um orçamento de DJ'));

      expect(result.stopReason, AgentStopReason.needsConfirmation);
      expect(result.altersErp, isFalse);
      expect(result.executes, isFalse);
      expect(result.replyText, contains('Confirma'));
      expect(await repository.listAll(), isEmpty);
      expect(issuerPort.capturedFor, isEmpty);
    });

    test('cliente ausente é bloqueado com pergunta e nada é gravado', () async {
      final engine = buildEngine(
        arguments: {
          'items': [
            {'name': 'DJ', 'quantity': 1, 'unitPriceCents': 100000},
          ],
        },
      );

      final result = await engine.run(turn('cria um orçamento'));

      expect(result.stopReason, AgentStopReason.needsInput);
      expect(result.replyText.toLowerCase(), contains('cliente'));
      expect(await repository.listAll(), isEmpty);
    });

    test('item ausente é bloqueado com pergunta e nada é gravado', () async {
      final engine = buildEngine(
        arguments: {'clientDisplayName': 'Maria Souza', 'items': []},
      );

      final result = await engine.run(turn('cria um orçamento'));

      expect(result.stopReason, AgentStopReason.needsInput);
      expect(result.replyText.toLowerCase(), contains('itens'));
      expect(await repository.listAll(), isEmpty);
    });
  });

  group('create_quote — execução confirmada e verificada', () {
    test(
      'confirmado: cria rascunho, confirma por leitura de volta e nasce '
      'elegível para PDF',
      () async {
        final engine = buildEngine();

        final staged = await engine.run(turn('Cria orçamento DJ'));
        expect(staged.stopReason, AgentStopReason.needsConfirmation);

        final committed = await engine.run(
          turn('sim, confirma', confirmed: true),
        );

        expect(committed.executes, isTrue);
        expect(committed.verified, isTrue);

        final quotes = await repository.listAll();
        expect(quotes, hasLength(1));
        final quote = quotes.single;
        expect(quote.status, QuoteStatus.draft);
        expect(quote.number, startsWith('ORC-2026-'));
        expect(quote.clientSnapshot.displayName, 'Sérgio Gustavo Tanaka');
        expect(quote.items, hasLength(2));
        // 2 × R$ 800,00 + 1 × R$ 1.900,00 − R$ 50,00 = R$ 3.450,00
        expect(quote.subtotalCents, 350000);
        expect(quote.totalCents, 345000);
        expect(quote.companySnapshot, isNotNull);

        // The issuer was frozen BEFORE persisting, for the same id.
        expect(issuerPort.capturedFor, [quote.id]);
        expect(issuerPort.rolledBack, isEmpty);
      },
    );

    test('repetir o mesmo pedido no mesmo dia não duplica o orçamento', () async {
      final engine = buildEngine();

      await engine.run(turn('Cria orçamento DJ'));
      await engine.run(turn('sim', confirmed: true));
      final firstId = (await repository.listAll()).single.id;

      await engine.run(turn('Cria orçamento DJ'));
      await engine.run(turn('sim', confirmed: true));

      final quotes = await repository.listAll();
      expect(quotes, hasLength(1));
      expect(quotes.single.id, firstId);
    });

    test('um pedido diferente no mesmo dia cria outro orçamento', () async {
      final engine = buildEngine();
      await engine.run(turn('Cria orçamento DJ'));
      await engine.run(turn('sim', confirmed: true));

      final other = buildEngine(
        arguments: {...payload, 'clientDisplayName': 'Outro Cliente'},
      );
      await other.run(turn('Cria orçamento DJ'));
      await other.run(turn('sim', confirmed: true));

      expect(await repository.listAll(), hasLength(2));
    });

    test('a composição e os valores sobrevivem à releitura do repositório', () async {
      final engine = buildEngine();
      await engine.run(turn('Cria orçamento DJ'));
      await engine.run(turn('sim', confirmed: true));

      final persisted = (await repository.listAll()).single;
      final reread = await repository.findById(persisted.id);

      expect(reread, isNotNull);
      expect(reread!.items.map((item) => item.name), [
        'DJ com sonorização',
        'Iluminação cênica',
      ]);
      expect(reread.items.map((item) => item.quantity), [2, 1]);
      expect(reread.items.map((item) => item.lineTotalCents), [160000, 190000]);
      expect(reread.totalCents, 345000);
      expect(reread.clientSnapshot.displayName, 'Sérgio Gustavo Tanaka');
    });
  });

  group('create_quote — falhas nunca viram sucesso', () {
    test(
      'falha de persistência: nada é gravado e o logo congelado é liberado',
      () async {
        final engine = buildEngine();
        await engine.run(turn('Cria orçamento DJ'));

        repository.failNextInsert = true;
        final committed = await engine.run(turn('sim', confirmed: true));

        expect(committed.executes, isFalse);
        expect(committed.verified, isFalse);
        expect(await repository.listAll(), isEmpty);
        expect(issuerPort.rolledBack, isNotEmpty);
      },
    );

    test('gravação não relida é reportada como alteração não confirmada', () async {
      final engine = buildEngine(readById: (_) async => null);

      await engine.run(turn('Cria orçamento DJ'));
      final committed = await engine.run(turn('sim', confirmed: true));

      expect(committed.executes, isFalse);
      expect(committed.verified, isFalse);
      expect(committed.altersErp, isTrue);
      expect(committed.replyText.toLowerCase(), contains('não'));
    });

    test('sem perfil de empresa: rascunho é criado, mas o PDF fica bloqueado', () async {
      issuerPort = _FakeIssuerPort(configured: false);
      final engine = buildEngine();

      await engine.run(turn('Cria orçamento DJ'));
      final committed = await engine.run(turn('sim', confirmed: true));

      expect(committed.executes, isTrue);
      expect(committed.verified, isTrue);

      final quote = (await repository.listAll()).single;
      expect(quote.companySnapshot, isNull);
      expect(committed.replyText.toLowerCase(), contains('pdf'));
    });
  });

  // ---------------------------------------------------------------------------
  // Identidade da proposta.
  //
  // O defeito corrigido tinha duas faces: a identidade do rascunho era uma
  // impressão digital PARCIAL dos campos comerciais somada ao DIA DO RELÓGIO.
  // Isso fundia propostas distintas (campos omitidos) e duplicava a mesma
  // proposta (o dia mudava). Os testes abaixo travam as duas faces.
  // ---------------------------------------------------------------------------
  group('create_quote — identidade da proposta', () {
    group('resolução da operação (porta)', () {
      test('a mesma proposta repetida devolve o rascunho criado', () async {
        final first = await buildPort().execute(payload);
        expect(first.succeeded, isTrue);
        expect(first.verified, isTrue);
        expect(first.data!['created'], isTrue);
        expect(first.data!['alreadyExisted'], isFalse);

        final second = await buildPort().execute(payload);

        expect(second.verified, isTrue);
        expect(second.data!['created'], isFalse);
        expect(second.data!['alreadyExisted'], isTrue);
        expect(second.recordId, first.recordId);

        expect(await repository.listAll(), hasLength(1));
        // A repetição não congela um segundo emissor: o rascunho já tem o dele.
        expect(issuerPort.capturedFor, hasLength(1));
      });

      test('a mesma proposta retomada no dia seguinte não duplica', () async {
        final first = await buildPort().execute(payload);
        expect(first.data!['created'], isTrue);

        // Retomada (ou retry) cruzando a meia-noite.
        now = DateTime(2026, 10, 15, 9, 0);
        final second = await buildPort().execute(payload);

        expect(second.data!['alreadyExisted'], isTrue);
        expect(second.recordId, first.recordId);
        expect(await repository.listAll(), hasLength(1));
      });

      test('a data do evento gera uma proposta independente', () async {
        final first = await buildPort().execute(payload);

        final other = await buildPort().execute({
          ...payload,
          'eventDate': '2026-12-01',
        });

        expect(other.data!['created'], isTrue);
        expect(other.recordId, isNot(first.recordId));
        expect(await repository.listAll(), hasLength(2));
      });

      test('convidados, unidade, tipo de cliente e observações também', () async {
        Future<int> countAfter(Map<String, Object?> variant) async {
          final before = (await repository.listAll()).length;
          await buildPort().execute(variant);
          return (await repository.listAll()).length - before;
        }

        expect(await countAfter(payload), 1);
        expect(await countAfter({...payload, 'guestCount': 300}), 1);
        expect(
          await countAfter({
            ...payload,
            'items': [
              {
                'name': 'DJ com sonorização',
                'unit': 'diária',
                'quantity': 2,
                'unitPriceCents': 80000,
              },
              {
                'name': 'Iluminação cênica',
                'unit': 'un',
                'quantity': 1,
                'unitPriceCents': 190000,
              },
            ],
          }),
          1,
        );
        expect(await countAfter({...payload, 'clientType': 'company'}), 1);
        expect(await countAfter({...payload, 'notes': 'Entrada às 20h'}), 1);
        expect(await countAfter({...payload, 'venueName': 'Villa Aurora'}), 1);

        // Nenhuma variante foi engolida como repetição da primeira.
        expect(await repository.listAll(), hasLength(6));
        expect(issuerPort.capturedFor, hasLength(6));
      });

      test('um rascunho de geração anterior não é duplicado', () async {
        // O id existe no banco real (ORC-2026-0009) e não é reproduzível hoje:
        // a geração anterior derivava de `sessionId` + token de uso único.
        repository = FakeQuoteRepository(
          initialQuotes: [
            seededDraft(
              id: 'asst-quote-794ae6993318be35',
              number: 'ORC-2026-0009',
            ),
          ],
        );

        final outcome = await buildPort().execute(payload);

        expect(outcome.verified, isTrue);
        expect(outcome.data!['alreadyExisted'], isTrue);
        expect(outcome.recordId, 'asst-quote-794ae6993318be35');
        expect(await repository.listAll(), hasLength(1));
        // Reconhecer o rascunho existente não congela emissor nenhum.
        expect(issuerPort.capturedFor, isEmpty);
      });

      test('proposta já registrada fora de rascunho é conflito, não duplicata',
          () async {
        repository = FakeQuoteRepository(
          initialQuotes: [
            seededDraft(
              id: 'asst-quote-794ae6993318be35',
              number: 'ORC-2026-0009',
              status: QuoteStatus.approved,
            ),
          ],
        );

        final outcome = await buildPort().execute(payload);

        expect(outcome.succeeded, isFalse);
        expect(outcome.verified, isFalse);
        expect(outcome.failureReason, contains('já existe'));
        expect(outcome.failureReason, contains('ORC-2026-0009'));
        expect(await repository.listAll(), hasLength(1));
        expect(issuerPort.capturedFor, isEmpty);
      });

      test('identidade explícita separa propostas de campos idênticos', () async {
        final a = await buildPort().execute({
          ...payload,
          'operationId': 'proposta-A',
        });
        final b = await buildPort().execute({
          ...payload,
          'operationId': 'proposta-B',
        });

        expect(a.data!['created'], isTrue);
        expect(b.data!['created'], isTrue);
        expect(a.recordId, isNot(b.recordId));
        expect((await repository.listAll()), hasLength(2));

        // Repetir a MESMA operação nomeada retoma o mesmo rascunho.
        final replay = await buildPort().execute({
          ...payload,
          'operationId': 'proposta-A',
        });
        expect(replay.data!['alreadyExisted'], isTrue);
        expect(replay.recordId, a.recordId);
        expect(await repository.listAll(), hasLength(2));
      });

      test('falha ANTES da gravação: o retry cria exatamente um orçamento',
          () async {
        repository.failNextInsert = true;
        final failed = await buildPort().execute(payload);

        expect(failed.succeeded, isFalse);
        expect(failed.verified, isFalse);
        expect(await repository.listAll(), isEmpty);
        // O emissor congelado para uma gravação que não aconteceu é liberado.
        expect(issuerPort.rolledBack, isNotEmpty);

        final retried = await buildPort().execute(payload);

        expect(retried.verified, isTrue);
        expect(retried.data!['created'], isTrue);
        expect(await repository.listAll(), hasLength(1));
      });

      test('falha DEPOIS da gravação: o retry retoma o rascunho, sem duplicar',
          () async {
        // Grava, mas não consegue reler — o caso que reporta alteração não
        // confirmada. É exatamente aqui que um retry duplicaria.
        final written = await buildPort(
          readById: (_) async => null,
        ).execute(payload);

        expect(written.succeeded, isTrue);
        expect(written.verified, isFalse);
        expect(await repository.listAll(), hasLength(1));

        final retried = await buildPort().execute(payload);

        expect(retried.verified, isTrue);
        expect(retried.data!['alreadyExisted'], isTrue);
        expect(await repository.listAll(), hasLength(1));
      });

      test('não conseguir verificar não vira "não existe": nada é gravado',
          () async {
        final outcome = await buildPort(
          readById: (_) async => throw StateError('leitura indisponível'),
        ).execute(payload);

        expect(outcome.succeeded, isFalse);
        expect(outcome.verified, isFalse);
        expect(outcome.failureReason, contains('não consegui verificar'));
        expect(await repository.listAll(), isEmpty);
        expect(issuerPort.capturedFor, isEmpty);
      });

      test('a leitura de volta confere a proposta inteira, não só o id',
          () async {
        // O id resolvido aponta para um rascunho que NÃO é a proposta combinada
        // (data do evento diferente). Reportar sucesso aqui seria fundir duas
        // propostas silenciosamente.
        repository = FakeQuoteRepository(
          initialQuotes: [
            seededDraft(id: 'divergente', number: 'ORC-2026-0099'),
          ],
        );
        final diverging = (await repository.listAll()).single.copyWith(
          eventSnapshot: QuoteEventSnapshot(
            name: 'Casamento Tanaka',
            date: DateTime(2027, 1, 5),
          ),
        );

        final outcome = await buildPort(
          readById: (_) async => diverging,
        ).execute(payload);

        // `succeeded` aqui só significa "o ERP pode ter mudado" (o registro
        // divergente existe). O que não pode acontecer — e é o que este teste
        // trava — é a operação ser dada como bem-sucedida.
        expect(outcome.verified, isFalse);
        expect(outcome.failureReason, contains('não corresponde'));
        expect(issuerPort.capturedFor, isEmpty);
      });
    });

    group('fluxo confirmado (Write Guard → leitura de volta)', () {
      test('confirmar duas vezes a mesma proposta cria um único orçamento',
          () async {
        final engine = buildEngine();

        await engine.run(turn('Cria orçamento DJ'));
        final first = await engine.run(turn('sim', confirmed: true));
        expect(first.executes, isTrue);
        expect(first.verified, isTrue);

        await engine.run(turn('Cria orçamento DJ'));
        final again = await engine.run(turn('sim', confirmed: true));

        expect(again.executes, isTrue);
        expect(again.verified, isTrue);
        expect(await repository.listAll(), hasLength(1));
      });

      test('a confirmação de um dia para o outro não cria segundo orçamento',
          () async {
        final engine = buildEngine();

        await engine.run(turn('Cria orçamento DJ'));
        now = DateTime(2026, 10, 15, 9, 0);
        final committed = await engine.run(turn('sim', confirmed: true));

        expect(committed.verified, isTrue);
        expect(await repository.listAll(), hasLength(1));
      });

      test('novo evento com os mesmos itens e valores cria orçamento separado',
          () async {
        final engine = buildEngine();
        await engine.run(turn('Cria orçamento DJ'));
        await engine.run(turn('sim', confirmed: true));

        final otherEvent = buildEngine(
          arguments: {...payload, 'eventName': 'Aniversário de 15 anos'},
        );
        await otherEvent.run(turn('Cria orçamento DJ'));
        await otherEvent.run(turn('sim', confirmed: true));

        expect(await repository.listAll(), hasLength(2));
      });
    });

    // -------------------------------------------------------------------------
    // Decisão do Product Owner:
    //   "Para uma nova proposta comercial, iniciar uma nova operação com
    //    operationId próprio, preservando o orçamento anterior e evitando
    //    confundir eventos diferentes."
    //
    // E, do fluxo comercial já estabelecido:
    //   "preparar a proposta, solicitar confirmação e somente então criar o
    //    orçamento."
    // -------------------------------------------------------------------------
    group('nova operação nomeada (decisão do PO)', () {
      test('a nova operação preserva o orçamento anterior intacto', () async {
        final first = await buildPort().execute({
          ...payload,
          'operationId': 'proposta-original',
        });
        final original = (await repository.listAll()).single;

        final second = await buildPort().execute({
          ...payload,
          'operationId': 'proposta-revisada',
        });

        expect(second.data!['created'], isTrue);
        expect(second.recordId, isNot(first.recordId));

        final quotes = await repository.listAll();
        expect(quotes, hasLength(2));

        // O orçamento anterior continua exatamente como estava: nenhum campo
        // comercial, estado ou numeração foi tocado.
        final stillThere = quotes.firstWhere((q) => q.id == original.id);
        expect(stillThere.number, original.number);
        expect(stillThere.status, original.status);
        expect(stillThere.eventSnapshot.name, original.eventSnapshot.name);
        expect(stillThere.clientSnapshot.displayName,
            original.clientSnapshot.displayName);
        expect(stillThere.items.map((i) => i.name).toList(),
            original.items.map((i) => i.name).toList());
        expect(stillThere.items.map((i) => i.lineTotalCents).toList(),
            original.items.map((i) => i.lineTotalCents).toList());
        expect(stillThere.discountCents, original.discountCents);
        expect(stillThere.totalCents, original.totalCents);
        expect(stillThere.companySnapshot?.logoReference,
            original.companySnapshot?.logoReference);
      });

      test('o operationId atravessa a confirmação (prepare → confirm)', () async {
        // Prova o fluxo comercial inteiro: a proposta é PREPARADA (nada é
        // gravado), o usuário CONFIRMA, e só então o orçamento é criado — com a
        // identidade nomeada que foi proposta, não com outra inventada no
        // momento da confirmação.
        final engine = buildEngine(
          arguments: {...payload, 'operationId': 'proposta-nomeada'},
        );

        final staged = await engine.run(turn('Cria orçamento DJ'));
        expect(staged.stopReason, AgentStopReason.needsConfirmation);
        expect(staged.executes, isFalse);
        expect(await repository.listAll(), isEmpty);

        final committed = await engine.run(turn('sim', confirmed: true));
        expect(committed.executes, isTrue);
        expect(committed.verified, isTrue);

        final quotes = await repository.listAll();
        expect(quotes, hasLength(1));
        expect(quotes.single.id, startsWith(QuoteProposalIdentity.explicitPrefix));
      });

      test('pedir de novo a mesma operação confirmada retoma o orçamento',
          () async {
        final arguments = {...payload, 'operationId': 'proposta-nomeada'};

        final engine = buildEngine(arguments: arguments);
        await engine.run(turn('Cria orçamento DJ'));
        await engine.run(turn('sim', confirmed: true));
        final created = (await repository.listAll()).single;

        // Um pedido inteiramente novo, em outra sessão, com o MESMO
        // operationId: é a mesma operação, logo o mesmo orçamento.
        session = AgentSession(id: 's-quote-retomada');
        final retry = buildEngine(arguments: arguments);
        await retry.run(turn('Cria orçamento DJ'));
        final committed = await retry.run(turn('sim', confirmed: true));

        expect(committed.executes, isTrue);
        expect(committed.verified, isTrue);
        final quotes = await repository.listAll();
        expect(quotes, hasLength(1));
        expect(quotes.single.id, created.id);
      });

      test('nova operação nomeada NÃO reusa o emissor do orçamento anterior',
          () async {
        await buildPort().execute({...payload, 'operationId': 'op-1'});
        expect(issuerPort.capturedFor, hasLength(1));

        await buildPort().execute({...payload, 'operationId': 'op-2'});

        // Dois orçamentos independentes congelam o emissor cada um para o seu
        // próprio id — nenhuma logo emprestada de outro orçamento.
        expect(issuerPort.capturedFor, hasLength(2));
        expect(issuerPort.capturedFor.toSet(), hasLength(2));
      });
    });
  });

  group('create_quote — data do evento', () {
    test('ISO (contrato do schema): a data é persistida e volta na releitura',
        () async {
      await buildPort().execute({...payload, 'eventDate': '2026-11-20'});

      final quote = (await repository.listAll()).single;
      expect(quote.eventSnapshot.date, DateTime(2026, 11, 20));
    });

    test('DD/MM/AAAA: a data que o usuário digita também é persistida',
        () async {
      // Antes: `DateTime.tryParse('20/11/2026')` devolvia null e a data era
      // descartada em silêncio — o orçamento nascia sem data de evento e nada
      // avisava. Este é o defeito que o teste fixa.
      await buildPort().execute({...payload, 'eventDate': '20/11/2026'});

      final quote = (await repository.listAll()).single;
      expect(quote.eventSnapshot.date, DateTime(2026, 11, 20));
    });

    test('as duas grafias da mesma data são a MESMA proposta', () async {
      // A identidade canônica usa o dia do evento: se cada grafia gerasse um
      // dia diferente (ou nenhum), o mesmo pedido duplicaria o orçamento.
      await buildPort().execute({...payload, 'eventDate': '2026-11-20'});
      await buildPort().execute({...payload, 'eventDate': '20/11/2026'});

      expect(await repository.listAll(), hasLength(1));
    });

    test('data irreconhecível não é inventada: fica nula, sem chute', () async {
      await buildPort().execute({...payload, 'eventDate': 'dezembro'});

      final quote = (await repository.listAll()).single;
      expect(quote.eventSnapshot.date, isNull);
      expect(quote.eventSnapshot.name, 'Casamento Tanaka');
    });
  });
}
