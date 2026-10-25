import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:flutter_test/flutter_test.dart';

/// FASE 4E — the assistant once answered "ORC-2026-0015" while the only
/// persisted quote was "ORC-2026-0014". These tests pin the two mechanisms that
/// make that impossible: the verified number is handed to the reasoner as a fact
/// (A) and enforced on the final text (B).

class _ScriptedReasoner implements AgentReasoner {
  _ScriptedReasoner(this.responses);

  final List<AgentReasonerResponse> responses;
  final List<AgentReasonerRequest> requests = [];
  int _index = 0;

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    requests.add(request);
    if (_index < responses.length) return responses[_index++];
    return const AgentReasonerResponse(content: 'fim');
  }
}

class _VerifiedWriteTool extends AgentWriteToolHandler {
  _VerifiedWriteTool(this.record);

  /// What the module read back after the write — the authoritative record.
  final Map<String, Object?> record;

  int handleCalls = 0;

  @override
  String get name => 'create_quote';

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) async => const AgentWritePreparation(
    canProceed: true,
    summary: 'Vou criar o rascunho. Confirma?',
  );

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    handleCalls++;
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      verified: true,
      mutatesErp: true,
      data: {
        'operation': 'create_quote',
        'module': 'quote',
        'succeeded': true,
        'verified': true,
        'record': record,
      },
    );
  }
}

AgentTool _writeTool() => const AgentTool(
  name: 'create_quote',
  description: 'fake write',
  kind: AgentToolKind.write,
);
/// The real shape `CreateEventAgentTool` returns: a verified event snapshot plus
/// the deterministic sentence the module built. No public number, by design.
class _AgendaWriteTool extends AgentWriteToolHandler {
  int handleCalls = 0;

  @override
  String get name => 'create_event';

  @override
  Future<AgentWritePreparation> prepare(
    AgentToolCall call,
    AgentToolContext context,
  ) async => const AgentWritePreparation(
    canProceed: true,
    summary: 'Vou agendar. Confirma?',
  );

  @override
  Future<AgentToolResult> handle(
    AgentToolCall call,
    AgentToolContext context,
  ) async {
    handleCalls++;
    return AgentToolResult(
      callId: call.id,
      name: name,
      ok: true,
      verified: true,
      mutatesErp: true,
      data: const {
        'verified': {
          'title': 'Festa de Aniversario - CLIENTE TESTE',
          'startIso': '2026-12-10T20:00:00',
          'endIso': '2026-12-10T21:00:00',
          'notes': null,
        },
        'summary': '"Festa de Aniversario - CLIENTE TESTE" em 10/12/2026, '
            'das 20:00 às 21:00',
      },
    );
  }
}/// A write whose read-back produced `ORC-2026-0014`.
const Map<String, Object?> _verifiedRecord = {
  'quoteNumber': 'ORC-2026-0014',
  'clientName': 'CLIENTE TESTE ANIVERSARIO',
  'totalLabel': r'R$ 900,00',
  'created': true,
};

void main() {
  group('VerifiedWriteReconciliation — número verificado', () {
    AgentToolResult result({
      bool ok = true,
      bool verified = true,
      Object? data,
    }) => AgentToolResult(
      callId: 'c1',
      name: 'create_quote',
      ok: ok,
      verified: verified,
      mutatesErp: true,
      data: data,
    );

    test('lê o número do record devolvido pela leitura de confirmação', () {
      final number = VerifiedWriteReconciliation.verifiedNumber(
        result(data: {'record': _verifiedRecord}),
      );
      expect(number, 'ORC-2026-0014');
    });

    test('não ancora quando a escrita não foi verificada', () {
      expect(
        VerifiedWriteReconciliation.verifiedNumber(
          result(verified: false, data: {'record': _verifiedRecord}),
        ),
        isNull,
      );
    });

    test('não ancora quando o resultado não foi bem-sucedido', () {
      expect(
        VerifiedWriteReconciliation.verifiedNumber(
          result(ok: false, data: {'record': _verifiedRecord}),
        ),
        isNull,
      );
    });

    test('não ancora quando o record não traz número público', () {
      expect(
        VerifiedWriteReconciliation.verifiedNumber(
          result(data: {'record': {'clientName': 'X'}}),
        ),
        isNull,
      );
      expect(
        VerifiedWriteReconciliation.verifiedNumber(result(data: 'texto')),
        isNull,
      );
      expect(VerifiedWriteReconciliation.verifiedNumber(result()), isNull);
    });

    // ------------------------------------------------------------------ B

    test('B: substitui o número alucinado pelo número verificado', () {
      final out = VerifiedWriteReconciliation.reconcile(
        text: 'Orçamento criado e verificado: ORC-2026-0015 (rascunho).',
        result: result(data: {'record': _verifiedRecord}),
      );

      expect(out.text, contains('ORC-2026-0014'));
      expect(out.text, isNot(contains('ORC-2026-0015')));
      expect(out.corrected, isTrue);
      expect(out.divergences, ['ORC-2026-0015']);
      expect(out.diagnostic, contains('ORC-2026-0015->ORC-2026-0014'));
    });

    test('B: corrige todas as ocorrências divergentes', () {
      final out = VerifiedWriteReconciliation.reconcile(
        text: 'ORC-2026-0015 gravado. Consulte o ORC-2026-0015.',
        result: result(data: {'record': _verifiedRecord}),
      );

      expect('ORC-2026-0015'.allMatches(out.text), isEmpty);
      expect('ORC-2026-0014'.allMatches(out.text), hasLength(2));
      expect(out.divergences, ['ORC-2026-0015']);
    });

    test('B: texto já correto passa intacto', () {
      const original = 'O rascunho ORC-2026-0014 foi criado e verificado.';
      final out = VerifiedWriteReconciliation.reconcile(
        text: original,
        result: result(data: {'record': _verifiedRecord}),
      );

      expect(out.text, original);
      expect(out.corrected, isFalse);
      expect(out.diagnostic, isNull);
    });

    test('B: número de outro tipo (contrato/fatura) nunca é reescrito', () {
      const original = 'Orçamento ORC-2026-0014 criado a partir do '
          'contrato CTR-2026-0003 e da fatura NF-2026-0007.';
      final out = VerifiedWriteReconciliation.reconcile(
        text: original,
        result: result(data: {'record': _verifiedRecord}),
      );

      expect(out.text, original);
      expect(out.corrected, isFalse);
    });

    test('B: texto sem citação e texto vazio não são tocados', () {
      final withText = VerifiedWriteReconciliation.reconcile(
        text: 'Pronto, o rascunho foi gravado.',
        result: result(data: {'record': _verifiedRecord}),
      );
      expect(withText.text, 'Pronto, o rascunho foi gravado.');
      expect(withText.corrected, isFalse);

      final empty = VerifiedWriteReconciliation.reconcile(
        text: '',
        result: result(data: {'record': _verifiedRecord}),
      );
      expect(empty.text, '');
    });

    test('B: sem escrita verificada o texto nunca é reescrito', () {
      // A read turn may legitimately cite other records.
      const original = 'Encontrei ORC-2026-0015 e ORC-2026-0009.';
      final out = VerifiedWriteReconciliation.reconcile(
        text: original,
        result: result(verified: false, data: {'record': _verifiedRecord}),
      );

      expect(out.text, original);
      expect(out.corrected, isFalse);
    });

    test('A: a instrução de ancoragem nomeia o número verificado', () {
      final instruction = VerifiedWriteReconciliation.anchorInstruction(
        VerifiedWriteIdentity.publicNumber('ORC-2026-0014'),
      );
      expect(instruction, contains('RESULTADO VERIFICADO'));
      expect(instruction, contains('ORC-2026-0014'));
      expect(instruction, contains('É proibido citar'));
    });
  });

  group('Agent Core — resposta ancorada na escrita verificada', () {
    test('a narrativa alucinada não chega ao usuário', () async {
      final write = _VerifiedWriteTool(_verifiedRecord);
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_quote', arguments: {}),
          ],
        ),
        // O modelo "lembra" o número seguinte em vez de ler o resultado.
        const AgentReasonerResponse(
          content: 'Orçamento criado e verificado: ORC-2026-0015 (rascunho, '
              r'R$ 900,00).',
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool()],
      );

      final session = AgentSession();
      final first = await engine.run(
        AgentTurn(text: 'cria o orçamento', session: session),
      );
      expect(first.stopReason, AgentStopReason.needsConfirmation);
      expect(write.handleCalls, 0);

      final second = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(write.handleCalls, 1);
      expect(second.verified, isTrue);
      expect(second.replyText, contains('ORC-2026-0014'));
      expect(second.replyText, isNot(contains('ORC-2026-0015')));
      expect(
        second.diagnostics.any(
          (d) => d.contains('replyNumberDivergence') &&
              d.contains('ORC-2026-0014'),
        ),
        isTrue,
        reason: 'a divergência precisa ficar auditável',
      );
    });

    test('o fato verificado é entregue ao reasoner (A)', () async {
      final write = _VerifiedWriteTool(_verifiedRecord);
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_quote', arguments: {}),
          ],
        ),
        const AgentReasonerResponse(content: 'Pronto.'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool()],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'cria o orçamento', session: session));
      await engine.run(AgentTurn(text: 'sim', session: session));

      final last = reasoner.requests.last;
      final systemFacts = last.messages
          .where((m) => m.role == AgentRole.system)
          .map((m) => m.content)
          .join('\n');
      expect(systemFacts, contains('RESULTADO VERIFICADO'));
      expect(systemFacts, contains('ORC-2026-0014'));
    });

    test('resposta já correta permanece exatamente como o modelo escreveu',
        () async {
      final write = _VerifiedWriteTool(_verifiedRecord);
      const correctReply =
          'Orçamento ORC-2026-0014 criado e verificado (rascunho).';
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_quote', arguments: {}),
          ],
        ),
        const AgentReasonerResponse(content: correctReply),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [_writeTool()],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'cria o orçamento', session: session));
      final second = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(second.replyText, correctReply);
      expect(
        second.diagnostics.any((d) => d.contains('replyNumberDivergence')),
        isFalse,
      );
    });
  });

  // --------------------------------------------------------------------------
  // Agenda: the entity has no public number of its own. This is the gap recorded
  // in the handoff — a verified `create_event` used to produce no anchor at all,
  // so a quote number recalled by the model reached the user unchecked.
  // --------------------------------------------------------------------------

  group('VerifiedWriteReconciliation — agenda (sem número público)', () {
    AgentToolResult agendaResult() => AgentToolResult(
      callId: 'c1',
      name: 'create_event',
      ok: true,
      verified: true,
      mutatesErp: true,
      data: {
        'verified': {
          'title': 'Festa de Aniversario - CLIENTE TESTE',
          'startIso': '2026-12-10T20:00:00',
          'endIso': '2026-12-10T21:00:00',
          'notes': null,
        },
        'summary':
            '"Festa de Aniversario - CLIENTE TESTE" em 10/12/2026, das 20:00 '
                'às 21:00',
      },
    );

    test('a escrita de agenda tem identidade própria (evento, não número)', () {
      final identity = VerifiedWriteReconciliation.identityOf(agendaResult());

      expect(identity, isNotNull);
      expect(identity!.kind, VerifiedWriteIdentityKind.eventRecord);
      expect(identity.publicNumber, isNull);
      expect(identity.title, 'Festa de Aniversario - CLIENTE TESTE');
      expect(identity.summary, contains('10/12/2026'));
      // Nada de número: a agenda nunca expõe um número público próprio.
      expect(VerifiedWriteReconciliation.verifiedNumber(agendaResult()), isNull);
    });

    test('a instrução de ancoragem descreve o evento e proíbe número', () {
      final instruction = VerifiedWriteReconciliation.anchorInstruction(
        VerifiedWriteReconciliation.identityOf(agendaResult())!,
      );

      expect(instruction, contains('RESULTADO VERIFICADO'));
      expect(instruction, contains('Festa de Aniversario - CLIENTE TESTE'));
      expect(instruction, contains('10/12/2026'));
      expect(instruction, contains('NÃO'));
      expect(instruction, contains('número de orçamento'));
    });

    test('não reescreve: sem número verificado não há para onde corrigir', () {
      const original = 'Compromisso gravado na agenda para 10/12/2026, 20:00.';
      final out = VerifiedWriteReconciliation.reconcile(
        text: original,
        result: agendaResult(),
      );

      expect(out.text, original);
      expect(out.corrected, isFalse);
      expect(out.authoritativeNumber, isNull);
    });

    test('número sem respaldo no turno é detectado e auditado', () {
      final out = VerifiedWriteReconciliation.reconcile(
        text: 'Compromisso gravado. O orçamento segue o ORC-2026-0015.',
        result: agendaResult(),
        evidence: '',
      );

      // O texto não é mutilado — nenhum número real é conhecido para corrigir.
      expect(out.text, contains('ORC-2026-0015'));
      expect(out.corrected, isFalse);
      expect(out.unbackedNumbers, ['ORC-2026-0015']);
      expect(
        out.diagnostics,
        contains('replyUnbackedRecordNumber:ORC-2026-0015'),
      );
    });

    test('número realmente produzido por uma ferramenta do turno não é flagrado',
        () {
      final out = VerifiedWriteReconciliation.reconcile(
        text: 'Compromisso gravado. O orçamento segue o ORC-2026-0014.',
        result: agendaResult(),
        // Uma leitura do mesmo turno devolveu esse orçamento.
        evidence: '{"data":{"record":{"quoteNumber":"ORC-2026-0014"}}}',
      );

      expect(out.unbackedNumbers, isEmpty);
      expect(out.diagnostics, isEmpty);
    });

    test('turno de leitura nunca é tocado pela reconciliação', () {
      const original = 'Encontrei ORC-2026-0015 e ORC-2026-0009.';
      final out = VerifiedWriteReconciliation.reconcile(
        text: original,
        result: AgentToolResult(
          callId: 'c1',
          name: 'list_quotes',
          ok: true,
          verified: false,
          data: {'quotes': []},
        ),
        evidence: '',
      );

      expect(out.text, original);
      expect(out.diagnostics, isEmpty);
    });

    test('escrita de agenda não verificada não ancora nada', () {
      final out = VerifiedWriteReconciliation.reconcile(
        text: 'Gravado: ORC-2026-0015.',
        result: AgentToolResult(
          callId: 'c1',
          name: 'create_event',
          ok: true,
          verified: false,
          mutatesErp: true,
          data: const {
            'verified': {'title': 'X', 'startIso': 'a', 'endIso': 'b'},
          },
        ),
        evidence: '',
      );

      expect(out.text, 'Gravado: ORC-2026-0015.');
      expect(out.diagnostics, isEmpty);
    });
  });

  group('Agent Core — escrita de agenda ancorada no evento real', () {
    test('o evento verificado é entregue ao reasoner e o número é auditado',
        () async {
      final write = _AgendaWriteTool();
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(
          toolCalls: [
            AgentToolCall(id: 'c1', name: 'create_event', arguments: {}),
          ],
        ),
        // O modelo "lembra" de um orçamento que nenhuma ferramenta produziu.
        const AgentReasonerResponse(
          content: 'Compromisso gravado e verificado. O orçamento em si segue '
              'o ORC-2026-0015 (rascunho, R\$ 900,00).',
        ),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([write]),
        tools: [
          const AgentTool(
            name: 'create_event',
            description: 'fake agenda write',
            kind: AgentToolKind.write,
          ),
        ],
      );

      final session = AgentSession();
      await engine.run(AgentTurn(text: 'agenda isso', session: session));
      final second = await engine.run(AgentTurn(text: 'sim', session: session));

      expect(write.handleCalls, 1);
      expect(second.verified, isTrue);

      // A: o fato verificado do evento chegou ao reasoner.
      final systemFacts = reasoner.requests.last.messages
          .where((m) => m.role == AgentRole.system)
          .map((m) => m.content)
          .join('\n');
      expect(systemFacts, contains('RESULTADO VERIFICADO'));
      expect(systemFacts, contains('Festa de Aniversario - CLIENTE TESTE'));
      expect(systemFacts, contains('NÃO'));

      // B: a citação sem respaldo fica auditável (e o texto não é mutilado).
      expect(
        second.diagnostics.any(
          (d) => d.contains('replyUnbackedRecordNumber') &&
              d.contains('ORC-2026-0015'),
        ),
        isTrue,
        reason: 'a citação sem respaldo precisa ficar auditável',
      );
    });
  });

  group('Agent Core — data atual no contexto', () {
    test('o prompt informa a data de hoje e o dia da semana', () async {
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(content: 'ok'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([]),
        tools: const [],
        // 14/10/2026 é uma quarta-feira.
        clock: () => DateTime(2026, 10, 14, 18, 30),
      );

      await engine.run(AgentTurn(text: 'oi', session: AgentSession()));

      final system = reasoner.requests.first.messages
          .firstWhere((m) => m.role == AgentRole.system)
          .content;
      expect(system, contains('DATA ATUAL'));
      expect(system, contains('2026-10-14'));
      expect(system, contains('quarta-feira'));
    });

    test('a data informada acompanha o relógio do turno', () async {
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(content: 'ok'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([]),
        tools: const [],
        clock: () => DateTime(2027, 3, 1, 9), // segunda-feira
      );

      await engine.run(AgentTurn(text: 'oi', session: AgentSession()));

      final system = reasoner.requests.first.messages
          .firstWhere((m) => m.role == AgentRole.system)
          .content;
      expect(system, contains('2027-03-01'));
      expect(system, contains('segunda-feira'));
      // O relógio do turno é a única fonte: nada de data fixa no prompt.
      expect(system, isNot(contains('2026-10-14')));
    });
  });

  group('Agent Core — escolha da escrita (contrato do prompt)', () {
    // A escolha da ferramenta é do modelo; o que este teste fixa é a instrução
    // que o orienta. O achado da homologação 104 foi o roteamento de um pedido
    // de orçamento para `create_event` logo após uma escrita de agenda.
    Future<String> prompt() async {
      final reasoner = _ScriptedReasoner([
        const AgentReasonerResponse(content: 'ok'),
      ]);
      final engine = AgentCoreEngine(
        reasoner: reasoner,
        executor: AgentToolRouter([]),
        tools: const [],
        clock: () => DateTime(2026, 10, 14),
      );
      await engine.run(AgentTurn(text: 'oi', session: AgentSession()));
      return reasoner.requests.first.messages
          .firstWhere((m) => m.role == AgentRole.system)
          .content;
    }

    test('nomeia a ferramenta pelo artefato e proíbe herdar o turno anterior',
        () async {
      final system = await prompt();
      expect(system, contains('ESCOLHA DA ESCRITA'));
      expect(system, contains('create_quote'));
      expect(system, contains('create_event'));
      expect(system, contains('Nunca continue a operação do turno anterior'));
    });
  });
}
