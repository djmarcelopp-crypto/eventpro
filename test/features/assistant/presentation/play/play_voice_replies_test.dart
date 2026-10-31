import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_voice_output/play_voice_output.dart';
import 'package:eventpro/features/assistant/models/assistant_intent_type.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registra o que o DJ PRO AI mandaria falar — nenhum áudio real no teste.
class _RecordingVoiceOutput implements PlayVoiceOutput {
  _RecordingVoiceOutput({this.supported = true});

  final bool supported;
  final List<String> spoken = [];
  int stops = 0;
  int disposals = 0;

  @override
  bool get isSupported => supported;

  @override
  Future<void> speak(String text) async => spoken.add(text);

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> dispose() async => disposals++;
}

class _FixedPipeline extends PlayLocalPipeline {
  _FixedPipeline(this.reply, AssistantCapabilities caps)
    : super(capabilities: caps);

  final String reply;
  int calls = 0;

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    calls++;
    return PlayPipelineResult(
      replyText: reply,
      intentType: AssistantIntentType.unknown,
      toolId: 'test.voice',
      correlationId: 'corr-$calls',
    );
  }
}

void main() {
  final caps = AssistantCapabilities(
    canOperationalIntelligence: true,
    canCommercialCopilot: true,
    canMultimodalIntelligence: true,
  );

  PlayConversationController build({
    required _FixedPipeline pipeline,
    _RecordingVoiceOutput? voice,
    bool enabled = true,
  }) => PlayConversationController(
    capabilities: caps,
    pipeline: pipeline,
    voiceOutput: voice,
    voiceRepliesEnabled: enabled,
    clock: () => DateTime.utc(2026, 10, 30, 20),
  );

  test('fala a mesma resposta que aparece na conversa', () async {
    final voice = _RecordingVoiceOutput();
    final controller = build(
      pipeline: _FixedPipeline('Claro. O evento é sábado às 20h.', caps),
      voice: voice,
    );

    await controller.send('Como está o evento de sábado?');

    expect(voice.spoken, ['Claro. O evento é sábado às 20h.']);
    expect(controller.messages.last.text, 'Claro. O evento é sábado às 20h.');
    controller.dispose();
  });

  test('silenciado não fala nada', () async {
    final voice = _RecordingVoiceOutput();
    final controller = build(
      pipeline: _FixedPipeline('Resposta qualquer.', caps),
      voice: voice,
      enabled: false,
    );

    await controller.send('Pergunta');

    expect(voice.spoken, isEmpty);
    controller.dispose();
  });

  test('silenciar interrompe a fala em curso', () async {
    final voice = _RecordingVoiceOutput();
    final controller = build(
      pipeline: _FixedPipeline('Resposta qualquer.', caps),
      voice: voice,
    );

    controller.setVoiceRepliesEnabled(false);

    expect(controller.voiceRepliesEnabled, isFalse);
    expect(voice.stops, greaterThanOrEqualTo(1));
    controller.dispose();
  });

  test('sem voz disponível a conversa continua normal', () async {
    final voice = _RecordingVoiceOutput(supported: false);
    final controller = build(
      pipeline: _FixedPipeline('Resposta qualquer.', caps),
      voice: voice,
    );

    await controller.send('Pergunta');

    expect(controller.canSpeakReplies, isFalse);
    expect(voice.spoken, isEmpty);
    expect(controller.messages.last.role, PlayMessageRole.play);
    controller.dispose();
  });

  test('turno novo do usuário corta a fala anterior', () async {
    final voice = _RecordingVoiceOutput();
    final controller = build(
      pipeline: _FixedPipeline('Resposta.', caps),
      voice: voice,
    );

    await controller.send('primeira');
    await controller.send('segunda');

    expect(voice.spoken.length, 2);
    expect(voice.stops, greaterThanOrEqualTo(2));
    controller.dispose();
  });

  test('a fala é limpa de Markdown antes de ir para o sintetizador', () async {
    final voice = _RecordingVoiceOutput();
    final controller = build(
      pipeline: _FixedPipeline('**Pronto.** O evento está no ar. 🎉', caps),
      voice: voice,
    );

    await controller.send('status');

    expect(voice.spoken.single, 'Pronto. O evento está no ar.');
    controller.dispose();
  });

  group('controle de voz no cabeçalho', () {
    /// A abertura é idêntica à referência: só "DJ PRO AI" e "Online". O
    /// controle entra quando a conversa começa.
    Future<void> startConversation(WidgetTester tester) async {
      await tester.enterText(find.byType(TextField), 'oi');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
    }

    testWidgets('na abertura o botão de voz não aparece', (tester) async {
      final voice = _RecordingVoiceOutput();
      await tester.pumpWidget(
        MaterialApp(
          home: PlayPage(capabilities: caps, voiceOutput: voice),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('dj_pro_voice_toggle')), findsNothing);
      expect(find.text('DJ PRO AI'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
    });

    testWidgets('com sintetizador o botão aparece e alterna', (tester) async {
      final voice = _RecordingVoiceOutput();
      await tester.pumpWidget(
        MaterialApp(
          home: PlayPage(capabilities: caps, voiceOutput: voice),
        ),
      );
      await tester.pump();
      await startConversation(tester);

      final toggle = find.byKey(const Key('dj_pro_voice_toggle'));
      expect(toggle, findsOneWidget);
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

      await tester.tap(toggle);
      await tester.pump();

      expect(find.byIcon(Icons.volume_off_rounded), findsOneWidget);
    });

    testWidgets('sem sintetizador o botão não aparece', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: PlayPage(capabilities: caps)),
      );
      await tester.pump();

      expect(find.byKey(const Key('dj_pro_voice_toggle')), findsNothing);
    });
  });
}
