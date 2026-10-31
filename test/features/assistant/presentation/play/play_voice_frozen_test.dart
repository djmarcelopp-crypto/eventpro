// Congelamento da voz do DJ PRO AI (31/10/2026).
//
// A decisão de produto é: o DJ PRO AI responde **só em texto**. Estes testes
// existem para que uma mudança futura não reintroduza áudio sem querer — e para
// provar que o silêncio não custa nada ao agente.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/app/providers/play_voice_output_provider.dart';
import 'package:eventpro/features/assistant/domain/play_voice_output/play_voice_output.dart';

void main() {
  group('voz congelada', () {
    test('o app não injeta sintetizador nenhum', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final voice = container.read(playVoiceOutputProvider);

      expect(voice, isA<UnsupportedPlayVoiceOutput>());
      expect(
        voice.isSupported,
        isFalse,
        reason: 'é isto que esconde o controle 🔊 do cabeçalho',
      );
    });

    test('falar não produz nada e não lança', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final voice = container.read(playVoiceOutputProvider);
      await voice.speak('Bom dia, Marcelo.');
      await voice.stop();
      await voice.dispose();
    });

    test('a preparação de fala continua intacta para quando a voz voltar', () {
      // O texto não é falado hoje, mas a limpeza de Markdown continua sendo o
      // contrato entre a resposta do agente e o canal de voz.
      final spoken = playVoiceTextForSpeech('**Pronto.** Cerveja gelada 🍺');
      expect(spoken, 'Pronto. Cerveja gelada');
    });
  });
}
