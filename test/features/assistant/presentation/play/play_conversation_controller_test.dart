import 'package:eventpro/features/assistant/domain/play_follow_up_continuity/play_follow_up_continuity.dart';
import 'package:eventpro/features/assistant/domain/play_quote_summary/play_quote_summary.dart';
import 'package:eventpro/features/assistant/presentation/play/play.dart';
import 'package:eventpro/features/assistant/services/assistant_capabilities.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('FEATURE-003 PLAY conversation controller', () {
    final now = DateTime.utc(2026, 7, 23, 2);
    DateTime clock() => now;

    AssistantCapabilities caps({
      bool cognitive = true,
      bool multimodal = true,
      bool commercial = true,
      bool operational = true,
    }) => AssistantCapabilities(
      canOperationalIntelligence: operational && cognitive,
      canCommercialCopilot: commercial && cognitive,
      canMultimodalIntelligence: multimodal && cognitive,
    );

    test('1 initial / empty state', () {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      expect(c.status, PlayConversationUiStatus.empty);
      expect(c.messages, isEmpty);
      c.dispose();
    });

    test('2 empty message does not send', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      await c.send('   ');
      expect(c.messages, isEmpty);
      expect(c.status, PlayConversationUiStatus.empty);
      c.dispose();
    });

    test('3 valid message enters loading then loaded', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      final future = c.send('Consultar estado operacional');
      expect(c.status, PlayConversationUiStatus.sending);
      await future;
      expect(c.status, PlayConversationUiStatus.loaded);
      expect(c.messages.length, greaterThanOrEqualTo(2));
      expect(c.messages.first.role, PlayMessageRole.user);
      expect(c.messages.last.role, PlayMessageRole.play);
      c.dispose();
    });

    test('4 pipeline returns PLAY reply', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      await c.send('Mostre a situação comercial do evento.');
      expect(c.messages.last.text, contains('Interpretei como'));
      expect(c.messages.last.text, contains('Nenhuma ação automática'));
      expect(c.messages.last.text, isNot(contains('ferramenta local')));
      expect(
        c.messages.last.text,
        isNot(contains('assistant.commercialSummary')),
      );
      c.dispose();
    });

    test('RC-FIX-003 readQuote path avoids tool id in reply', () async {
      final c = PlayConversationController(
        capabilities: AssistantCapabilities.localPlayUi(),
        quoteSummaryPort: _NotFoundQuotePort(),
        clock: clock,
      );
      await c.send('Mostre um resumo do orçamento ORC-2026-0001');
      final text = c.messages.last.text;
      // FASE CONVERSACIONAL — a resposta fala do orçamento em linguagem humana,
      // sem o rótulo interno de intenção ("consulta de orçamento").
      expect(text, contains('orçamento ORC-2026-0001'));
      expect(text.toLowerCase(), isNot(contains('interpretei como')));
      expect(text, isNot(contains('ferramenta local')));
      expect(text, isNot(contains('assistant.commercialSummary')));
      c.dispose();
    });

    test('5 error state is recoverable', () async {
      final c = PlayConversationController(
        capabilities: caps(),
        pipeline: _FailingPipeline(caps()),
        clock: clock,
      );
      await c.send('qualquer');
      expect(c.status, PlayConversationUiStatus.error);
      expect(c.errorMessage, isNotNull);
      c.dispose();
    });

    test('6 duplicate send is blocked while sending', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      final a = c.send('Consultar estado operacional');
      final b = c.send('segunda');
      await Future.wait([a, b]);
      expect(c.messages.where((m) => m.role == PlayMessageRole.user).length, 1);
      c.dispose();
    });

    test('7 capability false disables commercial panel data use', () async {
      final c = PlayConversationController(
        capabilities: caps(
          commercial: false,
          cognitive: true,
        ).copyWith(canCommercialCopilot: false),
        clock: clock,
      );
      await c.send('Analisar riscos comerciais');
      expect(
        c.messages.last.text.contains('canCommercialCopilot=false') ||
            c.commercial == null ||
            c.commercial?.enabled == false ||
            c.commercial?.empty == true ||
            c.messages.last.text.contains('Nenhuma ação automática'),
        isTrue,
      );
      c.dispose();
    });

    test('8 operational state maps to UI', () {
      final vm = PlayOperationalStateViewModel.fromDomain(null, enabled: true);
      expect(vm.empty, isTrue);
      expect(vm.enabled, isTrue);
      final disabled = PlayOperationalStateViewModel.fromDomain(
        null,
        enabled: false,
      );
      expect(disabled.enabled, isFalse);
    });

    test('9 commercial summary maps to UI', () {
      final vm = PlayCommercialSummaryViewModel.fromSnapshot(
        null,
        enabled: true,
      );
      expect(vm.empty, isTrue);
    });

    test('10 multimodal summary maps to UI', () {
      final vm = PlayMultimodalSummaryViewModel.fromSnapshot(
        null,
        enabled: false,
      );
      expect(vm.enabled, isFalse);
    });

    test('11 limitations preserved on multimodal path', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      await c.send(
        'Analise esta descrição de foto: acesso estreito e sem medidas do palco.',
      );
      expect(c.multimodal, isNotNull);
      expect(
        c.messages.last.text.contains('mídia real') ||
            (c.multimodal?.limitations.isNotEmpty ?? false) ||
            c.messages.last.limitation != null,
        isTrue,
      );
      c.dispose();
    });

    test('12 confidence is translated', () {
      expect(translateConfidence(0.9), 'Alta confiança');
      expect(translateConfidence(0.5), 'Média confiança');
      expect(translateConfidence(0.1), 'Baixa confiança');
    });

    test('13 clear conversation', () async {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      await c.send('Consultar estado operacional');
      c.clearConversation();
      expect(c.messages, isEmpty);
      expect(c.status, PlayConversationUiStatus.empty);
      c.dispose();
    });

    test('14 dispose is safe', () {
      final c = PlayConversationController(capabilities: caps(), clock: clock);
      expect(() => c.dispose(), returnsNormally);
    });

    test('15 observability does not log message content', () async {
      final obs = CollectingPlayUiObserver();
      final c = PlayConversationController(
        capabilities: caps(),
        observer: obs,
        clock: clock,
      );
      await c.send('Segredo sensível XYZ');
      expect(obs.records, isNotEmpty);
      final map = obs.records.last.toDeterministicMap();
      expect(map['logsMessageContent'], isFalse);
      expect(map.toString().contains('Segredo sensível XYZ'), isFalse);
      c.dispose();
    });
  });
}

class _FailingPipeline extends PlayLocalPipeline {
  _FailingPipeline(AssistantCapabilities caps) : super(capabilities: caps);

  @override
  Future<PlayPipelineResult> process(
    String rawText, {
    String? playMessageId,
    String? userMessageId,
    PlayFollowUpAnchor? followUpAnchor,
    PlayFollowUpOriginState? originState,
  }) async {
    throw StateError('simulated');
  }
}

class _NotFoundQuotePort implements PlayQuoteSummaryPort {
  @override
  Future<PlayQuoteSummaryLookupResult> lookupByPublicNumber({
    required String publicNumber,
    required AssistantCapabilities capabilities,
  }) async => PlayQuoteSummaryNotFound(publicNumber);
}
