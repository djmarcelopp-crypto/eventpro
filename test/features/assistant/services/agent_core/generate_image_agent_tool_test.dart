import 'dart:typed_data';

import 'package:eventpro/features/assistant/domain/agent_core/agent_core.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_generated_image_inbox.dart';
import 'package:eventpro/features/assistant/domain/play_generated_image/play_image_generation_port.dart';
import 'package:eventpro/features/assistant/services/agent_core/generate_image_agent_tool.dart';
import 'package:flutter_test/flutter_test.dart';

/// `generate_image` é um write handler porque o ritual é o das escritas: nada
/// acontece sem confirmação explícita. Mas ele **não** toca o ERP.
///
/// Os testes travam as duas metades disso: o `prepare` é o gate de custo visível
/// (provedor configurado + gasto autorizado + estimativa em valor) e todo
/// resultado sai com `mutatesErp: false`, porque uma imagem é um artefato da
/// conversa — nunca uma alteração operacional.
void main() {
  final bytes = Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]);

  AgentToolContext context({bool confirmed = false}) => AgentToolContext(
        session: AgentSession(id: 'sessao-1'),
        userText: 'gere uma imagem do palco',
        userConfirmed: confirmed,
      );

  AgentToolCall call({String? prompt = 'Palco premium dourado'}) =>
      AgentToolCall(
        id: 'call-1',
        name: GenerateImageAgentTool.toolName,
        arguments: prompt == null ? const {} : {'prompt': prompt},
      );

  /// Porta controlada: cada teste declara exatamente o cenário que quer.
  _FakeImagePort port({
    bool configured = true,
    bool authorized = true,
    bool mock = false,
    double? cost = 0.042,
    PlayImageGenerationOutcome? outcome,
    Object? throws,
  }) {
    return _FakeImagePort(
      isConfigured: configured,
      isAuthorized: authorized,
      isMock: mock,
      estimatedCostUsd: cost,
      outcome: outcome,
      throws: throws,
    );
  }

  group('catálogo', () {
    test('nome e tipo são os do write declarado', () {
      final tool = GenerateImageAgentTool(
        port: port(),
        inbox: PlayGeneratedImageInbox(),
      );

      expect(tool.name, 'generate_image');
      expect(tool.kind, AgentToolKind.write);
    });
  });

  group('prepare — gate de custo visível', () {
    test('sem descrição pede a descrição, sem inventar prompt', () async {
      final tool = GenerateImageAgentTool(
        port: port(),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(prompt: null), context());

      expect(preparation.canProceed, isFalse);
      expect(preparation.missingSlots, contains('prompt'));
      expect(preparation.question, contains('imagem'));
    });

    test('descrição só com espaços não vira prompt', () async {
      final tool = GenerateImageAgentTool(
        port: port(),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(prompt: '   '), context());

      expect(preparation.canProceed, isFalse);
      expect(preparation.missingSlots, contains('prompt'));
    });

    test('provedor não configurado bloqueia explicando instalação', () async {
      final tool = GenerateImageAgentTool(
        port: port(configured: false, cost: null),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(), context());

      expect(preparation.canProceed, isFalse);
      expect(
        preparation.conflicts,
        contains('image_provider_not_configured'),
      );
      expect(preparation.question, contains('configurada'));
    });

    test('gasto não autorizado bloqueia explicando o custo', () async {
      final tool = GenerateImageAgentTool(
        port: port(authorized: false),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(), context());

      expect(preparation.canProceed, isFalse);
      expect(
        preparation.conflicts,
        contains('image_generation_not_authorized'),
      );
      expect(preparation.question, contains('custo'));
    });

    test('caminho válido traz o prompt e a estimativa em valor', () async {
      final tool = GenerateImageAgentTool(
        port: port(cost: 0.042),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(), context());

      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('Palco premium dourado'));
      expect(preparation.summary, contains('0.042'));
      expect(preparation.summary, contains('não é fatura'));
      expect(preparation.preview!.operation, 'generate_image');
      expect(preparation.preview!.parameters['prompt'],
          'Palco premium dourado');
      expect(preparation.preview!.parameters['provider'], isNotEmpty);
      expect(
        preparation.preview!.changes.join(' '),
        contains('Nenhum dado do ERP'),
      );
    });

    test('preview conceitual é anunciado como sem custo', () async {
      final tool = GenerateImageAgentTool(
        port: port(mock: true, cost: null),
        inbox: PlayGeneratedImageInbox(),
      );

      final preparation = await tool.prepare(call(), context());

      expect(preparation.canProceed, isTrue);
      expect(preparation.summary, contains('nenhum'));
      expect(preparation.summary, contains('preview conceitual'));
    });
  });

  group('handle — imagem real no chat, ERP intacto', () {
    test('deposita a imagem no canal de turno e não muta o ERP', () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(port: port(), inbox: inbox);

      final result = await tool.handle(call(), context(confirmed: true));

      expect(result.ok, isTrue);
      expect(result.verified, isTrue);
      expect(result.mutatesErp, isFalse);
      expect(result.data, isA<Map<String, Object?>>());

      final data = result.data! as Map<String, Object?>;
      expect(data['imageGenerated'], isTrue);
      expect(data['isMock'], isFalse);
      expect(data['provider'], 'openai.gpt-image');
      expect(data['byteLength'], bytes.length);
      expect(data['notice'], contains('Imagem real'));

      // A imagem chegou inteira ao chat, e só uma vez.
      expect(inbox.pendingCount, 1);
      final delivered = inbox.take();
      expect(delivered.single.bytes, bytes);
      expect(inbox.pendingCount, 0);
    });

    test('imagem de preview conceitual é declarada como tal', () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(
        port: port(
          mock: true,
          cost: null,
          outcome: PlayImageGenerationOutcome.generated(
            _image(bytes: bytes, isMock: true),
          ),
        ),
        inbox: inbox,
      );

      final result = await tool.handle(call(), context(confirmed: true));

      final data = result.data! as Map<String, Object?>;
      expect(data['isMock'], isTrue);
      expect(data['notice'], contains('não é o resultado de um provedor pago'));
      expect(inbox.take().single.isMock, isTrue);
    });

    test('falha do provedor vira erro do tool, sem imagem no chat', () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(
        port: port(
          outcome: PlayImageGenerationOutcome.failed(
            errorCode: 'paid_generation_disabled',
            errorMessage: 'A geração de imagem está desabilitada no backend.',
            retryable: false,
          ),
        ),
        inbox: inbox,
      );

      final result = await tool.handle(call(), context(confirmed: true));

      expect(result.ok, isFalse);
      expect(result.error, 'paid_generation_disabled');
      expect(result.mutatesErp, isFalse);
      final data = result.data! as Map<String, Object?>;
      expect(data['retryable'], isFalse);
      expect(inbox.pendingCount, 0);
    });

    test('imagem sem bytes nunca é reportada como sucesso', () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(
        port: port(
          outcome: PlayImageGenerationOutcome.generated(
            _image(bytes: Uint8List(0)),
          ),
        ),
        inbox: inbox,
      );

      final result = await tool.handle(call(), context(confirmed: true));

      expect(result.ok, isFalse);
      expect(result.error, 'empty_image');
      expect(inbox.pendingCount, 0);
    });

    test('exceção do provedor não vaza para o turno', () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(
        port: port(throws: StateError('provider exploded')),
        inbox: inbox,
      );

      final result = await tool.handle(call(), context(confirmed: true));

      expect(result.ok, isFalse);
      expect(result.error, 'image_generation_failed');
      expect(inbox.pendingCount, 0);
    });

    test('sem descrição o handle falha em vez de gerar algo genérico',
        () async {
      final inbox = PlayGeneratedImageInbox();
      final tool = GenerateImageAgentTool(port: port(), inbox: inbox);

      final result = await tool.handle(call(prompt: null), context());

      expect(result.ok, isFalse);
      expect(result.error, 'missing_prompt');
      expect(inbox.pendingCount, 0);
    });
  });

  /// A estimativa exibida no `prepare` é a da tabela de **1024×1024**. Ela só é
  /// exata porque este handler pede exatamente esse formato: retrato e paisagem
  /// custam mais. Este grupo trava o acoplamento — mudar o tamanho pedido sem
  /// tornar a estimativa consciente do tamanho faria o usuário confirmar um
  /// gasto vendo um número menor que o real.
  group('tamanho pedido × estimativa de custo', () {
    test('o handler pede o formato quadrado que a tabela cobre', () async {
      final fake = port();
      final tool = GenerateImageAgentTool(
        port: fake,
        inbox: PlayGeneratedImageInbox(),
      );

      await tool.handle(call(), context(confirmed: true));

      expect(fake.lastRequest, isNotNull);
      expect(fake.lastRequest!.width, 1024);
      expect(fake.lastRequest!.height, 1024);
      expect(
        GenerateImageAgentTool.defaultWidth,
        GenerateImageAgentTool.defaultHeight,
        reason:
            'A estimativa de custo (ImageGenerationSettings'
            '.estimatedCostUsdPerImage) é do formato QUADRADO. Um pedido '
            'retrato/paisagem custa mais (low: US\$ 0,016 contra US\$ 0,011) e '
            'exigiria uma tabela por tamanho antes de ser introduzido.',
      );
    });
  });
}

PlayGeneratedImage _image({required Uint8List bytes, bool isMock = false}) {
  return PlayGeneratedImage(
    id: 'img-teste',
    bytes: bytes,
    mimeType: 'image/png',
    prompt: 'Palco premium dourado',
    providerId: isMock ? 'local.mock' : 'openai.gpt-image',
    createdAt: DateTime.utc(2026, 10, 14),
    model: isMock ? '' : 'gpt-image-1',
    size: '1024x1024',
    quality: 'medium',
    isMock: isMock,
  );
}

class _FakeImagePort implements PlayImageGenerationPort {
  _FakeImagePort({
    required this.isConfigured,
    required this.isAuthorized,
    required this.isMock,
    required this.estimatedCostUsd,
    this.outcome,
    this.throws,
  });

  @override
  final bool isConfigured;

  @override
  final bool isAuthorized;

  @override
  final bool isMock;

  @override
  final double? estimatedCostUsd;

  final PlayImageGenerationOutcome? outcome;
  final Object? throws;

  /// Última requisição recebida — permite travar o que foi pedido ao provedor.
  PlayImageGenerationRequest? lastRequest;

  @override
  String get providerId =>
      isMock ? 'local.mock' : 'openai.gpt-image';

  @override
  Future<PlayImageGenerationOutcome> generate(
    PlayImageGenerationRequest request,
  ) async {
    lastRequest = request;
    if (throws != null) {
      throw throws!;
    }
    return outcome ??
        PlayImageGenerationOutcome.generated(
          _image(
            bytes: Uint8List.fromList(const [0x89, 0x50, 0x4E, 0x47]),
            isMock: isMock,
          ),
        );
  }
}
