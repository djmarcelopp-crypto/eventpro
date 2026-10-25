// HOMOLOGAÇÃO — o DJ PRO AI CRIA ORÇAMENTO POR CONVERSA com o MODELO REAL.
//
// É a prova ponta a ponta que faltava: aqui **não** existe reasoner roteirizado
// nem repositório fake de produção. O cérebro é o `DeepSeekAgentReasoner` de
// produção falando com a Edge Function `djproai-model`; a escrita passa pelo
// `create_quote` real (`QuoteCreateWritePort` → `QuoteDraftCreationService`) e
// persiste em SQLite/Drift real, em banco EM MEMÓRIA (isolamento total).
//
// Fluxo exercitado, com dados descartáveis:
//
//   PEDIDO EM CONVERSA → modelo real escolhe `create_quote`
//     → Write Guard (resumo + pedido de confirmação, SEM gravar)
//     → "sim" → gravação → LEITURA DE VOLTA → resposta com a situação real
//     → repetir o mesmo pedido NÃO duplica (idempotência)
//     → cliente provisório (sem CPF/CNPJ) NÃO cria cadastro incompleto
//     → falha antes da gravação e falha depois da gravação nunca viram sucesso
//
// Capacidades: SOMENTE `canExecuteCreateQuote`. A homologação não liga leitura
// ampla nem qualquer outra escrita — a superfície é restrita ao que se quer
// provar, e as salvaguardas (Write Guard, leitura de volta, idempotência) são
// as de produção.
//
// Sem secrets no repositório: o teste é PULADO por padrão. Para rodar:
//
//   flutter test test/homologation/dj_pro_ai_create_quote_real_model_test.dart \
//     --dart-define-from-file=env.beta.json -r expanded
//
// `env.beta.json` está no `.gitignore` e nunca é commitado nem empacotado.
// Nenhum valor de credencial é impresso, gravado ou commitado por este teste.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/models/assistant_integration_mode.dart';
import 'package:eventpro/features/assistant/presentation/play/play_local_pipeline.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_gateway.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_core_routing_policy.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/deepseek_agent_reasoner.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quote_assistant_company_snapshot_port.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/data/repositories/drift_quote_repository.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_deletion_result.dart';
import 'package:eventpro/features/quotes/data/repositories/quote_repository.dart';
import 'package:eventpro/features/quotes/models/quote.dart';
import 'package:eventpro/features/quotes/models/quote_company_capture_status.dart';
import 'package:eventpro/features/quotes/models/quote_company_snapshot.dart';
import 'package:eventpro/features/quotes/models/quote_status.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/quotes/utils/quote_new_draft_company_snapshot_coordinator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const String _endpoint = String.fromEnvironment('DJPROAI_ENDPOINT');
const String _secret = String.fromEnvironment('DJPROAI_SECRET');

/// `--dart-define-from-file=env.beta.json` presente?
final bool _configured =
    _endpoint.trim().isNotEmpty && _secret.trim().isNotEmpty;

const String _skipReason =
    'homologação: rode com --dart-define-from-file=env.beta.json';

/// O pedido em conversa — o mesmo formato que o dono usa na UI real.
const String _order =
    'crie um orçamento para o cliente Maria Vitoria com 1 DJ a 800 reais';

/// Cliente provisório: só o nome, sem CPF/CNPJ.
const String _provisionalClient = 'Maria Vitoria';

final DateTime _clock = DateTime(2026, 10, 14, 9);

/// Evidência acumulada (nunca segredos), gravada em
/// `build/homologation_create_quote_evidence.txt` no fim da suíte real.
final List<String> _evidence = [];

void _record(String line) {
  _evidence.add(line);
  printOnFailure(line);
}

/// Registra as decisões do modelo real — inclusive os ARGUMENTOS que ele
/// escolheu (é assim que se prova que "800 reais" virou `unitPriceCents: 80000`
/// e não 800). Sem alterar nenhuma decisão do modelo.
class _RecordingReasoner implements AgentReasoner {
  _RecordingReasoner(this._inner);

  final AgentReasoner _inner;
  final List<String> decisions = [];
  final List<String> toolNames = [];
  final List<String> toolArgs = [];
  String? lastErrorCode;
  List<String> lastDiagnostics = const [];

  @override
  Future<AgentReasonerResponse> complete(AgentReasonerRequest request) async {
    final response = await _inner.complete(request);
    lastDiagnostics = response.diagnostics;
    if (response.isFailure) {
      lastErrorCode = response.error?.code;
      decisions.add('erro:${response.error?.code}');
    } else if (response.hasToolCalls) {
      decisions.add('tool_calls');
      for (final call in response.toolCalls) {
        toolNames.add(call.name);
        toolArgs.add('${call.name}(${jsonEncode(call.arguments)})');
      }
    } else {
      decisions.add('texto');
    }
    return response;
  }
}

/// Porta de repositório com falha de gravação injetável — o resto delega ao
/// repositório Drift real. É o que separa "falha antes da gravação" de "falha
/// depois da gravação" sem deixar de usar o caminho de produção.
class _FaultyQuoteRepository implements QuoteRepository {
  _FaultyQuoteRepository(this._inner);

  final QuoteRepository _inner;
  bool failInsert = false;

  @override
  Future<List<Quote>> listAll() => _inner.listAll();

  @override
  Future<Quote?> findById(String id) => _inner.findById(id);

  @override
  Future<Quote> insert(Quote quote) {
    if (failInsert) {
      throw StateError('falha simulada de gravação');
    }
    return _inner.insert(quote);
  }

  @override
  Future<void> update(Quote quote) => _inner.update(quote);

  @override
  Future<QuoteDeletionResult> delete(String id) => _inner.delete(id);
}

/// Emissor congelado de mentira: determinístico e sem asset/logo. Pode falhar
/// de propósito para provar a falha ANTES da gravação.
class _FakeIssuerPort implements AssistantQuoteCompanySnapshotPort {
  _FakeIssuerPort({this.configured = true, this.throwOnCapture = false});

  final bool configured;
  final bool throwOnCapture;
  final List<String> capturedFor = [];

  @override
  Future<QuoteNewDraftCompanySnapshotResult> capture({
    required String quoteId,
    required DateTime timestamp,
  }) async {
    if (throwOnCapture) {
      throw StateError('emissor indisponível');
    }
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
  Future<void> rollback(QuoteNewDraftCompanySnapshotResult? captured) async {}
}

/// Superfície de produção, restrita a `create_quote`, sobre Drift em memória.
class _Surface {
  _Surface(
    this.database, {
    bool issuerConfigured = true,
    bool issuerThrows = false,
    bool failInsert = false,
    bool readBackAlwaysNull = false,
  }) : repository = _FaultyQuoteRepository(DriftQuoteRepository(database)),
       issuer = _FakeIssuerPort(
         configured: issuerConfigured,
         throwOnCapture: issuerThrows,
       ) {
    repository.failInsert = failInsert;

    final service = QuoteDraftCreationService(
      repository,
      clock: () => _clock,
    );
    final port = QuoteCreateWritePort(
      createDraft: service.createDraft,
      readById: readBackAlwaysNull ? (_) async => null : repository.findById,
      listAll: repository.listAll,
      companySnapshotPort: issuer,
      clock: () => _clock,
    );

    // Capacidade RESTRITA: só criar orçamento. Nada de leitura ampla nem de
    // outras escritas — a homologação prova apenas o que precisa provar.
    capabilities = const AssistantCapabilities(
      integrationMode: AssistantIntegrationMode.erp,
      canExecuteCreateQuote: true,
    );

    tools = const AgentToolRegistry().enabled(capabilities: capabilities);

    engine = AgentCoreEngine(
      reasoner: brain,
      executor: AgentToolRouter([ModuleWriteAgentTool(port)]),
      tools: tools,
      capabilities: capabilities,
      policy: const AgentPolicy(maxSteps: 8),
      clock: () => _clock,
    );

    final toolModules = <String, String>{
      for (final tool in PlayToolRegistry.tools)
        tool.wireName: tool.module.name,
    };

    conversation = AgentCoreConversation(
      engine: engine,
      routing: AgentCoreRoutingPolicy(toolModules: toolModules),
    );

    pipeline = PlayLocalPipeline(
      capabilities: capabilities,
      agentCore: conversation,
      clock: () => _clock,
    );
  }

  final AppDatabase database;
  final _FaultyQuoteRepository repository;
  final _FakeIssuerPort issuer;

  late final _RecordingReasoner brain = _RecordingReasoner(
    DeepSeekAgentReasoner(
      client: http.Client(),
      endpointUrl: _endpoint,
      timeout: const Duration(seconds: 90),
    ),
  );

  late final AssistantCapabilities capabilities;
  late final List<AgentTool> tools;
  late final AgentCoreEngine engine;
  late final AgentCoreConversation conversation;
  late final PlayLocalPipeline pipeline;

  Future<List<Quote>> allQuotes() => repository.listAll();

  /// Quantos cadastros de cliente existem no banco (deve continuar 0: um
  /// cliente provisório não pode virar cadastro incompleto).
  Future<int> clientRowCount() async {
    final row = await database
        .customSelect('SELECT COUNT(*) AS c FROM clients')
        .getSingle();
    return row.read<int>('c');
  }
}

/// Pré-voo compacto: o host resolve e a função existe (401 sem bearer, de
/// propósito — nenhum token é gasto para provar a borda).
Future<void> _requireReachable() async {
  final uri = Uri.parse(_endpoint);
  final addresses = await InternetAddress.lookup(uri.host);
  expect(addresses, isNotEmpty, reason: 'DNS não resolveu ${uri.host}');

  final response = await http
      .post(
        uri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({
          'messages': [
            {'role': 'user', 'content': 'ping'},
          ],
        }),
      )
      .timeout(const Duration(seconds: 20));
  expect(
    response.statusCode,
    anyOf(401, 403),
    reason: 'a Edge Function não respondeu como borda autenticada '
        '(status ${response.statusCode}): ${response.body}',
  );
  _record('pré-voo: dns OK (${addresses.map((a) => a.address).join(', ')}) · '
      'http ${response.statusCode} sem bearer (esperado)');
}

void main() {
  tearDownAll(() {
    // Uma execução PULADA (suíte completa rodando `test/`) não pode apagar a
    // evidência da última homologação real.
    if (!_configured) return;
    final file = File('build/homologation_create_quote_evidence.txt');
    file.parent.createSync(recursive: true);
    // ANEXA em vez de sobrescrever: uma execução real — mesmo que falhe no
    // meio — nunca pode apagar a evidência da execução anterior.
    file.writeAsStringSync(
      '${file.existsSync() && file.lengthSync() > 0 ? '\n\n' : ''}'
      'HOMOLOGAÇÃO — DJ PRO AI cria orçamento por conversa (modelo real)\n'
      'gerado em: ${DateTime.now().toUtc().toIso8601String()}\n'
      'endpoint: ${Uri.parse(_endpoint).host}\n'
      'credencial configurada: SIM\n\n'
      '${_evidence.join('\n')}\n',
      mode: FileMode.append,
    );
  });

  group(
    'HOMOLOGAÇÃO — DJ PRO AI cria orçamento por conversa (modelo real)',
    () {
      late AppDatabase database;
      late _Surface surface;

      setUp(() async {
        database = AppDatabase(NativeDatabase.memory());
      });

      tearDown(() async {
        await database.close();
      });

      test(
        '1. o pedido por conversa NÃO grava nada sem confirmação (Write Guard)',
        () async {
          await _requireReachable();
          surface = _Surface(database);

          final result = await surface.pipeline.process(_order);
          final outcome = surface.pipeline.lastAgentOutcome!;

          _record('--- TESTE 1 (Write Guard) ---');
          _record('resposta: ${result.replyText}');
          _record('decisões: ${surface.brain.decisions}');
          _record('tools: ${surface.brain.toolArgs}');

          // O modelo REAL escolheu a ferramenta de escrita.
          expect(
            surface.brain.toolNames,
            contains('create_quote'),
            reason: 'o modelo não chamou create_quote; '
                'decisões: ${surface.brain.decisions}',
          );
          // E o Write Guard barrou a execução, pedindo confirmação.
          expect(outcome.stopReason, AgentStopReason.needsConfirmation);
          expect(outcome.executes, isFalse);
          expect(outcome.altersErp, isFalse);
          expect(outcome.verified, isFalse);
          // Nada foi gravado.
          expect(await surface.allQuotes(), isEmpty);
          expect(surface.issuer.capturedFor, isEmpty);
          expect(
            result.replyText.toLowerCase(),
            contains('confirma'),
            reason: 'o resumo precisa pedir confirmação: ${result.replyText}',
          );
        },
      );

      test(
        '2. confirmado: cria o rascunho, confirma por LEITURA DE VOLTA e '
        'informa a situação real',
        () async {
          await _requireReachable();
          surface = _Surface(database);

          final staged = await surface.pipeline.process(_order);
          expect(
            surface.pipeline.lastAgentOutcome!.stopReason,
            AgentStopReason.needsConfirmation,
            reason: 'o pedido deveria parar no Write Guard',
          );

          final committed = await surface.pipeline.process('sim');
          final outcome = surface.pipeline.lastAgentOutcome!;

          _record('--- TESTE 2 (confirmação + leitura de volta) ---');
          _record('resumo (turno 1): ${staged.replyText}');
          _record('resposta (turno 2): ${committed.replyText}');
          _record('decisões: ${surface.brain.decisions}');
          _record('tools: ${surface.brain.toolArgs}');

          expect(outcome.executes, isTrue, reason: 'a escrita não foi executada');
          expect(outcome.verified, isTrue, reason: 'sem leitura de volta');
          expect(outcome.altersErp, isTrue);

          final quotes = await surface.allQuotes();
          expect(quotes, hasLength(1));
          final quote = quotes.single;
          expect(quote.status, QuoteStatus.draft);
          expect(quote.number, startsWith('ORC-'));
          expect(quote.clientSnapshot.displayName, _provisionalClient);
          expect(quote.items, hasLength(1));
          expect(quote.items.single.name.toLowerCase(), contains('dj'));
          // O modelo real converteu "800 reais" → 80000 centavos.
          expect(
            quote.totalCents,
            80000,
            reason: 'o valor combinado era R\$ 800,00 — argumentos do modelo: '
                '${surface.brain.toolArgs}',
          );
          // Nasce elegível para PDF (emissor congelado).
          expect(quote.companySnapshot, isNotNull);

          final reply = committed.replyText.toLowerCase();
          expect(
            reply.contains(quote.number.toLowerCase()) ||
                reply.contains('rascunho') ||
                reply.contains('criad'),
            isTrue,
            reason: 'a resposta precisa informar o rascunho criado: '
                '${committed.replyText}',
          );
        },
      );

      test('3. repetir o mesmo pedido no mesmo dia NÃO duplica (idempotência)',
          () async {
        await _requireReachable();
        surface = _Surface(database);

        await surface.pipeline.process(_order);
        await surface.pipeline.process('sim');
        final afterFirst = await surface.allQuotes();
        expect(afterFirst, hasLength(1));
        final firstId = afterFirst.single.id;
        final firstNumber = afterFirst.single.number;

        // Mesmo pedido outra vez, no mesmo dia, na mesma conversa.
        final stagedAgain = await surface.pipeline.process(_order);
        final repeatOutcome = surface.pipeline.lastAgentOutcome!;

        // Diagnóstico ANTES de qualquer asserção: uma execução real que falhe
        // precisa deixar registrado o que o modelo realmente fez.
        _record('--- TESTE 3 (idempotência) ---');
        _record('turno 3 resposta: ${stagedAgain.replyText}');
        _record('turno 3 stopReason: ${repeatOutcome.stopReason} · '
            'executes: ${repeatOutcome.executes} · '
            'altersErp: ${repeatOutcome.altersErp} · '
            'verified: ${repeatOutcome.verified}');
        _record('tools (turno 1..3): ${surface.brain.toolArgs}');

        // Garantia dura 1 — nenhuma escrita sem confirmação explícita.
        expect(
          repeatOutcome.executes,
          isFalse,
          reason: 'o turno repetido executou uma escrita sem confirmação: '
              '${stagedAgain.replyText}',
        );
        // Garantia dura 2 — o turno repetido não pode ter duplicado nada.
        expect(
          await surface.allQuotes(),
          hasLength(1),
          reason: 'o turno repetido criou um segundo orçamento',
        );

        // Diante do pedido repetido o modelo real pode reagir de duas formas
        // legítimas: (a) reabrir o Write Guard pedindo confirmação de novo, ou
        // (b) responder em texto (ex.: "já existe") sem propor escrita.
        // Em (a) confirmamos, exercitando o caminho de deduplicação; em (b) o
        // turno já terminou sem escrita — e a deduplicação da gravação segue
        // coberta deterministicamente por
        // `quote_create_write_port_integration_test.dart`.
        final bool replayGuard =
            repeatOutcome.stopReason == AgentStopReason.needsConfirmation;
        expect(
          replayGuard || repeatOutcome.stopReason == AgentStopReason.completed,
          isTrue,
          reason: 'stopReason inesperado no pedido repetido: '
              '${repeatOutcome.stopReason} · ${stagedAgain.replyText}',
        );

        var lastReply = stagedAgain.replyText;
        if (replayGuard) {
          final committedAgain = await surface.pipeline.process('sim');
          final outcome = surface.pipeline.lastAgentOutcome!;
          _record('turno 4 resposta: ${committedAgain.replyText}');
          _record('turno 4 stopReason: ${outcome.stopReason} · '
              'executes: ${outcome.executes} · '
              'altersErp: ${outcome.altersErp} · '
              'verified: ${outcome.verified}');
          expect(
            outcome.executes,
            isTrue,
            reason: 'confirmado, a gravação idempotente deveria executar: '
                '${committedAgain.replyText}',
          );
          expect(
            outcome.verified,
            isTrue,
            reason: 'a leitura de volta precisa confirmar o orçamento '
                'existente: ${committedAgain.replyText}',
          );
          lastReply = committedAgain.replyText;
        }
        _record('tools (turnos finais): ${surface.brain.toolArgs}');

        // Garantia dura 3 — segue existindo um único orçamento, o mesmo de antes.
        final afterSecond = await surface.allQuotes();
        expect(
          afterSecond,
          hasLength(1),
          reason: 'o mesmo pedido não pode criar um segundo orçamento',
        );
        expect(afterSecond.single.id, firstId);
        expect(afterSecond.single.number, firstNumber);

        // Garantia dura 4 — o agente comunica a situação real da operação
        // (o número existente ou o fato de já existir rascunho criado).
        final reply = lastReply.toLowerCase();
        expect(
          reply.contains(firstNumber.toLowerCase()) ||
              reply.contains('existe') ||
              reply.contains('rascunho') ||
              reply.contains('criad'),
          isTrue,
          reason: 'a resposta precisa informar a situação real da operação '
              '(orçamento $firstNumber): $lastReply',
        );
      });

      test('4. cliente provisório (sem CPF/CNPJ) NÃO cria cadastro incompleto',
          () async {
        await _requireReachable();
        surface = _Surface(database);

        await surface.pipeline.process(_order);
        await surface.pipeline.process('sim');

        _record('--- TESTE 4 (cliente provisório) ---');
        _record('tools: ${surface.brain.toolArgs}');
        _record('cadastros de cliente no banco: ${await surface.clientRowCount()}');

        final quote = (await surface.allQuotes()).single;
        // O rascunho guarda o nome informado…
        expect(quote.clientSnapshot.displayName, _provisionalClient);
        // …sem inventar dado fiscal.
        expect(quote.clientSnapshot.document, isNull);
        // E sem criar cadastro incompleto na tabela de clientes.
        expect(
          await surface.clientRowCount(),
          0,
          reason: 'um cliente provisório não pode virar cadastro de cliente',
        );
      });

      test('5. falha ANTES da gravação (emissor indisponível): nada é gravado',
          () async {
        await _requireReachable();
        surface = _Surface(database, issuerThrows: true);

        final staged = await surface.pipeline.process(_order);
        expect(
          surface.pipeline.lastAgentOutcome!.stopReason,
          AgentStopReason.needsConfirmation,
        );

        final committed = await surface.pipeline.process('sim');
        final outcome = surface.pipeline.lastAgentOutcome!;

        _record('--- TESTE 5 (falha antes da gravação) ---');
        _record('turno 1 resposta: ${staged.replyText}');
        _record('turno 2 resposta: ${committed.replyText}');
        _record('stopReason: ${outcome.stopReason} · '
            'executes: ${outcome.executes} · verified: ${outcome.verified}');

        expect(outcome.executes, isFalse);
        expect(outcome.verified, isFalse);
        expect(await surface.allQuotes(), isEmpty);
      });

      test(
        '6. falha DEPOIS da gravação (leitura de volta nula): não vira sucesso',
        () async {
          await _requireReachable();
          surface = _Surface(database, readBackAlwaysNull: true);

          await surface.pipeline.process(_order);
          final committed = await surface.pipeline.process('sim');
          final outcome = surface.pipeline.lastAgentOutcome!;

          _record('--- TESTE 6 (falha depois da gravação) ---');
          _record('resposta: ${committed.replyText}');
          _record('stopReason: ${outcome.stopReason} · '
              'executes: ${outcome.executes} · altersErp: ${outcome.altersErp} · '
              'verified: ${outcome.verified}');

          // A gravação aconteceu…
          expect(await surface.allQuotes(), hasLength(1));
          // …mas sem leitura de volta ela NUNCA é reportada como sucesso.
          expect(outcome.executes, isFalse);
          expect(outcome.verified, isFalse);
          expect(outcome.altersErp, isTrue);
          expect(outcome.stopReason, AgentStopReason.error);
        },
      );
    },
    skip: _configured ? null : _skipReason,
  );
}
