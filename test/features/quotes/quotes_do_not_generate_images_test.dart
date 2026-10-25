// REGRA DE NEGÓCIO — imagens nos orçamentos do OPPER PRO.
//
// Este arquivo é a trava executável das regras 1, 2, 3, 6, 7 e 10:
//
//   1. criar/calcular orçamento não depende de geração de imagem;
//   2. a geração nunca é automática em criação, edição, salvamento ou exportação;
//   3. a geração visual é opcional e sob demanda, acionada explicitamente;
//   6. sem geração disponível, o orçamento continua funcionando;
//   7. a imagem é conceito ilustrativo — não altera itens, quantidades, preços,
//      cálculos nem condições comerciais;
//  10. criação de orçamento não chama o gerador, inclusive nos fluxos do
//      DJ PRO AI e na exportação de PDF.
//
// A regra 4 (sugestão sem insistência) e a 5 (custo + confirmação) são cobertas
// pelos testes do próprio ritual de escrita — ver
// `test/features/assistant/services/agent_core/generate_image_agent_tool_test.dart`.
//
// Três camadas de prova, deliberadamente redundantes porque a regra é um
// invariante arquitetural, não um detalhe:
//
//   * ESTRUTURAL — nenhum arquivo de orçamento/PDF/escrita referencia o gerador.
//   * CATÁLOGO   — a tool de imagem não tem keyword: a seleção determinística
//                  nunca a escolhe sozinha, e sem capability ela nem existe.
//   * RUNTIME    — criar orçamento e exportar PDF funcionam **enquanto** o
//                  provedor de imagem está programado para explodir se tocado.

import 'dart:io';
import 'dart:typed_data';

import 'package:eventpro/app/providers/agent_core_provider.dart';
import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_image_generation_port.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_definition.dart';
import 'package:eventpro/features/assistant/domain/tool_registry/play_tool_registry.dart';
import 'package:eventpro/features/assistant/services/agent_core/agent_tool_router.dart';
import 'package:eventpro/features/assistant/services/agent_core/generate_image_agent_tool.dart';
import 'package:eventpro/features/assistant/services/agent_core/module_write_agent_tool.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:eventpro/features/quotes/assistant/quote_create_write_port.dart';
import 'package:eventpro/features/quotes/pdf/models/quote_pdf_preview_state.dart';
import 'package:eventpro/features/quotes/pdf/providers/quote_pdf_preview_controller.dart';
import 'package:eventpro/features/quotes/pdf/providers/quote_pdf_providers.dart';
import 'package:eventpro/features/quotes/pdf/theme/quote_pdf_fonts.dart';
import 'package:eventpro/features/quotes/providers/quote_clock_provider.dart';
import 'package:eventpro/features/quotes/providers/quotes_provider.dart';
import 'package:eventpro/features/quotes/utils/quote_draft_creation_service.dart';
import 'package:eventpro/features/visual_preview/providers/visual_preview_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../quotes/fakes/fake_quote_repository.dart';
import '../quotes/fakes/quote_repository_test_overrides.dart';
import '../quotes/pdf/fakes/fake_quote_pdf_export_service.dart';
import '../quotes/pdf/fakes/fake_quote_pdf_generator.dart';
import '../quotes/pdf/fakes/fake_quote_pdf_logo_loader_service.dart';
import '../quotes/pdf/quote_pdf_test_helpers.dart';
import '../quotes/quotes_test_helpers.dart';

/// Provedor de imagem **canário**.
///
/// Não devolve imagem nenhuma: ele existe para provar que foi tocado. A
/// construção conta como toque, porque num fluxo que não deveria conhecer o
/// gerador nem a construção deveria acontecer.
class _ImageCanary implements PlayImageGenerationPort {
  _ImageCanary({this.throwOnGenerate = true});

  static int generateCalls = 0;
  static int prepareReads = 0;

  static void reset() {
    generateCalls = 0;
    prepareReads = 0;
  }

  final bool throwOnGenerate;

  @override
  String get providerId => 'canary.image';

  @override
  bool get isConfigured {
    prepareReads++;
    return true;
  }

  @override
  bool get isAuthorized {
    prepareReads++;
    return true;
  }

  @override
  bool get isMock => false;

  @override
  double? get estimatedCostUsd => 0.042;

  @override
  Future<PlayImageGenerationOutcome> generate(
    PlayImageGenerationRequest request,
  ) async {
    generateCalls++;
    if (throwOnGenerate) {
      throw StateError(
        'o gerador de imagem foi chamado durante um fluxo de orçamento',
      );
    }
    return PlayImageGenerationOutcome.generated(
      PlayGeneratedImage(
        id: 'canary',
        bytes: Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]),
        mimeType: 'image/png',
        prompt: request.prompt,
        providerId: providerId,
        createdAt: DateTime(2026, 10, 14),
      ),
    );
  }
}

AgentToolContext _context(String userText) =>
    AgentToolContext(session: AgentSession(id: 's'), userText: userText);

Map<String, Object?> _quoteArguments() => {
  'clientDisplayName': 'Maria Vitória',
  'eventName': 'Formatura 2026',
  'items': [
    {
      'name': 'Painel de LED P3 6x3m',
      'quantity': 1,
      'unitPriceCents': 450000,
    },
  ],
};

/// Caminho de escrita real do orçamento, montado como a produção o monta:
/// `ModuleWriteAgentTool` → `QuoteCreateWritePort` → `QuoteDraftCreationService`.
AgentToolRouter _routerWithQuoteWrite(PlayImageGenerationPort port) {
  final repository = FakeQuoteRepository();
  final creation = QuoteDraftCreationService(
    repository,
    clock: () => DateTime(2026, 10, 14, 21),
  );

  return AgentToolRouter([
    ModuleWriteAgentTool(
      QuoteCreateWritePort(
        createDraft: creation.createDraft,
        readById: repository.findById,
        listAll: repository.listAll,
        clock: () => DateTime(2026, 10, 14, 21),
      ),
    ),
    GenerateImageAgentTool(
      port: port,
      inbox: PlayGeneratedImageInbox(),
    ),
  ]);
}

/// Todo o código de produção que participa de orçamento, PDF e escrita.
List<File> _productionFilesForQuotePdfAndWrite() {
  final roots = [
    Directory('lib/features/quotes'),
  ];
  final files = <File>[];
  for (final root in roots) {
    files.addAll(
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((file) => file.path.endsWith('.dart')),
    );
  }
  return files;
}

void main() {
  setUp(_ImageCanary.reset);

  group('ESTRUTURAL — orçamento, PDF e escrita não conhecem o gerador', () {
    test('nenhum arquivo de orçamento/PDF referencia símbolos de imagem', () {
      // Símbolos que só existem no caminho de geração de imagem. Se qualquer um
      // aparecer num arquivo de orçamento, a regra 1/2 foi quebrada.
      const forbidden = [
        'PlayImageGenerationPort',
        'PlayImageGenerationRequest',
        'play_image_generation',
        'GenerateImageAgentTool',
        'generateImageAgentTool',
        'visualRenderProvider',
        'OpenAiImageRenderProvider',
        'playImageGenerationPort',
      ];

      final offenders = <String>[];
      for (final file in _productionFilesForQuotePdfAndWrite()) {
        final source = file.readAsStringSync();
        for (final symbol in forbidden) {
          if (source.contains(symbol)) {
            offenders.add('${file.path} → $symbol');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason:
            'O caminho de orçamento/PDF passou a referenciar a geração de '
            'imagem. A criação de orçamento não pode depender dela.\n'
            '${offenders.join('\n')}',
      );
    });

    test('o gerador só é conhecido por quem realmente gera a imagem', () {
      // Allowlist explícita: qualquer arquivo NOVO que passe a consumir a porta
      // falha este teste e precisa de justificativa consciente.
      const allowedConsumers = {
        'lib/app/providers/agent_core_provider.dart',
        'lib/features/assistant/domain/play_generated_image/play_image_generation_port.dart',
        'lib/features/assistant/services/agent_core/generate_image_agent_tool.dart',
        'lib/features/visual_preview/data/play_image_generation_port_adapter.dart',
        'lib/features/visual_preview/providers/visual_preview_providers.dart',
      };

      final consumers = <String>{};
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        if (source.contains('PlayImageGenerationPort')) {
          consumers.add(entity.path);
        }
      }

      expect(
        consumers.difference(allowedConsumers),
        isEmpty,
        reason: 'Novo consumidor da porta de geração de imagem sem revisão.',
      );
      // E a allowlist não pode ficar obsoleta em silêncio.
      expect(consumers, containsAll(allowedConsumers));
    });

    test('o serviço de criação de orçamento não aceita dependência de imagem', () {
      // O construtor é a prova mais direta: não existe parâmetro por onde um
      // gerador poderia entrar.
      final creation = QuoteDraftCreationService(
        FakeQuoteRepository(),
        clock: () => DateTime(2026, 10, 14),
      );
      expect(creation, isA<QuoteDraftCreationService>());

      final source = File(
        'lib/features/quotes/utils/quote_draft_creation_service.dart',
      ).readAsStringSync();
      expect(source.contains('Image'), isFalse);
    });
  });

  group('CATÁLOGO — a imagem nunca é escolhida sozinha', () {
    test('visual.generateImage não tem keyword: a seleção não a escolhe', () {
      final tool = PlayToolRegistry.tools.firstWhere(
        (entry) => entry.wireName == 'generate_image',
      );
      expect(
        tool.keywords,
        isEmpty,
        reason:
            'Uma keyword faria o seletor determinístico disparar a geração '
            'sem o usuário pedir.',
      );
    });

    test('a descrição restringe a imagem a pedido explícito do usuário', () {
      final tool = PlayToolRegistry.tools.firstWhere(
        (entry) => entry.wireName == 'generate_image',
      );
      final description = tool.description.toLowerCase();
      expect(description, contains('somente quando o usuário pedir'));
      expect(description, contains('não gera imagem de'));
      expect(
        description,
        contains('confirmação explícita'),
        reason: 'A regra 5 exige custo informado e confirmação.',
      );
    });

    test('sem a capability, a tool de imagem não existe no router', () {
      final withoutCapability = AgentToolRouter([
        if (AssistantCapabilities.localPlayUi().canExecuteGenerateImage)
          GenerateImageAgentTool(
            port: _ImageCanary(),
            inbox: PlayGeneratedImageInbox(),
          ),
      ]);
      expect(
        withoutCapability.registeredTools,
        isNot(contains('generate_image')),
      );
    });

    test('sem a capability, a tool nem aparece no catálogo ofertado', () {
      final readOnly = PlayToolRegistry.tools
          .where((tool) => tool.capability != PlayToolCapability.generateImage)
          .map((tool) => tool.wireName)
          .toList();
      expect(readOnly, isNot(contains('generate_image')));
    });
  });

  group('RUNTIME — DJ PRO AI cria orçamento sem tocar no gerador', () {
    test('o turno de criação de orçamento não chama o provedor de imagem',
        () async {
      final router = _routerWithQuoteWrite(_ImageCanary());

      // O ritual da escrita, exatamente como o Agent Core conduz: o `prepare` é
      // o que o usuário confirma, o `handle` é a execução.
      final writeHandler = router.writeHandlerFor('create_quote')!;
      final prepared = await writeHandler.prepare(
        AgentToolCall(
          id: 'c1',
          name: 'create_quote',
          arguments: _quoteArguments(),
        ),
        _context('crie um orçamento para a Maria Vitória'),
      );
      expect(prepared.canProceed, isTrue, reason: prepared.question ?? '');

      final result = await writeHandler.handle(
        AgentToolCall(
          id: 'c1',
          name: 'create_quote',
          arguments: _quoteArguments(),
        ),
        _context('sim, confirma'),
      );
      expect(result.ok, isTrue, reason: result.error ?? '');
      expect(result.mutatesErp, isTrue, reason: 'orçamento é mutação real');

      // A prova: o gerador de imagem não foi consultado nem chamado. Nenhuma
      // leitura de `isConfigured`/`isAuthorized` e nenhuma geração.
      expect(_ImageCanary.prepareReads, 0);
      expect(_ImageCanary.generateCalls, 0);
    });

    test('o orçamento continua funcionando com a geração indisponível',
        () async {
      // Provedor explicitamente NÃO configurado — o pior cenário da regra 6.
      final unavailable = _UnavailableImagePort();
      final router = _routerWithQuoteWrite(unavailable);

      final writeHandler = router.writeHandlerFor('create_quote')!;
      final result = await writeHandler.handle(
        AgentToolCall(
          id: 'c2',
          name: 'create_quote',
          arguments: _quoteArguments(),
        ),
        _context('sim, confirma'),
      );

      expect(result.ok, isTrue, reason: result.error ?? '');
      expect(unavailable.generateCalls, 0);
    });

    test('a imagem nunca é tratada como mutação do ERP (regra 7)', () async {
      final canary = _ImageCanary(throwOnGenerate: false);
      final router = _routerWithQuoteWrite(canary);
      final imageHandler = router.writeHandlerFor('generate_image')!;

      final prepared = await imageHandler.prepare(
        AgentToolCall(
          id: 'i1',
          name: 'generate_image',
          arguments: const {'prompt': 'palco conceitual'},
        ),
        _context('gere uma imagem do palco'),
      );
      expect(prepared.canProceed, isTrue, reason: prepared.question ?? '');
      // A prévia declara explicitamente que o ERP não é tocado.
      expect(
        prepared.preview!.changes.join(' ').toLowerCase(),
        contains('nenhum dado do erp'),
      );

      final result = await imageHandler.handle(
        AgentToolCall(
          id: 'i1',
          name: 'generate_image',
          arguments: const {'prompt': 'palco conceitual'},
        ),
        _context('sim, confirma'),
      );
      expect(result.ok, isTrue);
      expect(
        result.mutatesErp,
        isFalse,
        reason: 'uma imagem é artefato da conversa, não alteração operacional',
      );
      expect(_ImageCanary.generateCalls, 1);
    });
  });

  group('RUNTIME — exportação de PDF não chama o gerador (regra 10)', () {
    late FakeQuotePdfGenerator fakeGenerator;
    late FakeQuotePdfExportService fakeExport;
    late FakeQuotePdfLogoLoaderService fakeLogoLoader;
    late QuotePdfFonts fonts;

    setUpAll(() async {
      fonts = await loadQuotePdfTestFonts();
    });

    setUp(() {
      fakeGenerator = FakeQuotePdfGenerator();
      fakeExport = FakeQuotePdfExportService();
      fakeLogoLoader = FakeQuotePdfLogoLoaderService();
    });

    /// Container com os provedores de imagem **armadilhados**: ler qualquer um
    /// deles lança. Se a exportação de PDF dependesse do gerador de imagem, a
    /// geração falharia e o teste quebraria.
    Future<ProviderContainer> createContainer() async {
      final container = ProviderContainer(
        overrides: [
          quoteClockProvider.overrideWithValue(() => DateTime(2026, 10, 14)),
          quotePdfFontsProvider.overrideWith((ref) async => fonts),
          quotePdfGeneratorProvider.overrideWithValue(fakeGenerator),
          quotePdfLogoLoaderProvider.overrideWithValue(fakeLogoLoader),
          quotePdfExportServiceProvider.overrideWithValue(fakeExport),
          visualRenderProvider.overrideWith(
            (ref) => throw StateError(
              'a exportação de PDF leu o provedor de imagem',
            ),
          ),
          playImageGenerationPortProvider.overrideWith(
            (ref) => throw StateError(
              'a exportação de PDF leu a porta de geração de imagem',
            ),
          ),
          ...quoteRepositoryOverrides(),
        ],
      );

      await container.read(quotesProvider.notifier).addQuote(
        buildRichQuoteAddDraft(id: 'quote-pdf-1').copyWith(
          companySnapshot: sampleCompanySnapshot(),
          number: 'ORC-2026-0001',
          subtotalCents: 300000,
          totalCents: 295000,
        ),
      );
      return container;
    }

    Future<QuotePdfPreviewState> waitForTerminal(
      ProviderContainer container,
      String quoteId,
    ) async {
      final subscription = container.listen(
        quotePdfPreviewControllerProvider(quoteId),
        (_, _) {},
      );
      addTearDown(subscription.close);

      container.read(quotePdfPreviewControllerProvider(quoteId));
      for (var attempt = 0; attempt < 100; attempt++) {
        final current = container.read(
          quotePdfPreviewControllerProvider(quoteId),
        );
        if (current is! QuotePdfPreviewLoading) return current;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      return container.read(quotePdfPreviewControllerProvider(quoteId));
    }

    test('gera o PDF com os provedores de imagem armadilhados', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final state = await waitForTerminal(container, 'quote-pdf-1');

      expect(
        state,
        isA<QuotePdfPreviewReady>(),
        reason:
            'A exportação de PDF não pode depender do gerador de imagem. '
            'Se chegou aqui como falha, algum caminho do PDF leu um provedor '
            'de imagem.',
      );
      expect(fakeGenerator.generateCallCount, 1);
    });

    test('o documento gerado traz o valor comercial sem interferência', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final state = await waitForTerminal(container, 'quote-pdf-1');
      expect(state, isA<QuotePdfPreviewReady>());

      // Regra 7 — a imagem é ilustrativa: os números do orçamento vêm da
      // cotação, nunca de um artefato visual.
      final quote = container.read(quotesProvider.notifier).findById('quote-pdf-1');
      expect(quote, isNotNull);
      expect(quote!.subtotalCents, 300000);
      expect(quote.totalCents, 295000);
      expect(quote.items, isNotEmpty);
    });
  });
}

/// Provedor indisponível — a regra 6 diz que o orçamento não pode depender dele.
class _UnavailableImagePort implements PlayImageGenerationPort {
  int generateCalls = 0;

  @override
  String get providerId => 'none';

  @override
  bool get isConfigured => false;

  @override
  bool get isAuthorized => false;

  @override
  bool get isMock => false;

  @override
  double? get estimatedCostUsd => null;

  @override
  Future<PlayImageGenerationOutcome> generate(
    PlayImageGenerationRequest request,
  ) async {
    generateCalls++;
    return PlayImageGenerationOutcome.failed(
      errorCode: 'image_provider_not_configured',
      errorMessage: 'não configurado',
    );
  }
}
