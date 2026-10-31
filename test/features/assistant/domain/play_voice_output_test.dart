import 'package:eventpro/features/assistant/domain/play_voice_output/play_voice_output.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('playVoiceTextForSpeech', () {
    test('mantém a fala natural de uma resposta já humana', () {
      const reply =
          'Claro. O casamento da Ana está marcado para sábado às 20h. '
          'Quer que eu confirme a equipe?';
      expect(playVoiceTextForSpeech(reply), reply);
    });

    test('remove marcação Markdown que só existe na tela', () {
      const reply = '''
### Resumo
**Casamento Ana** — sábado, 20h.
- Local: *Espaço Jardim*
- Convidados: `180`

Veja em [o painel](https://eventpro.app/agenda).
''';
      final spoken = playVoiceTextForSpeech(reply);
      expect(spoken, isNot(contains('#')));
      expect(spoken, isNot(contains('*')));
      expect(spoken, isNot(contains('`')));
      expect(spoken, isNot(contains('http')));
      expect(spoken, contains('Casamento Ana'));
      expect(spoken, contains('Espaço Jardim'));
      expect(spoken, contains('o painel'));
      expect(spoken, isNot(contains('\n')));
    });

    test('não fala emoji nem glifos de lista', () {
      final spoken = playVoiceTextForSpeech('• Tudo pronto 🎉\n• Equipe avisada ✅');
      expect(spoken, isNot(contains('•')));
      expect(spoken, isNot(contains('🎉')));
      expect(spoken, contains('Tudo pronto'));
      expect(spoken, contains('Equipe avisada'));
    });

    test('quebra de linha vira pausa de frase, não texto corrido', () {
      // Sem isso, um item de lista cola no seguinte e a leitura sai atropelada,
      // como se fosse um parágrafo só.
      final spoken = playVoiceTextForSpeech(
        'Agenda de amanhã:\nReunião às 9h\nAlmoço com fornecedor às 12h',
      );
      expect(spoken, contains('9h. Almoço'));
    });

    test('pausa entre linhas não duplica pontuação existente', () {
      final spoken = playVoiceTextForSpeech(
        'Tudo certo.\nEquipe avisada.\nAgora é só esperar.',
      );
      expect(spoken, 'Tudo certo. Equipe avisada. Agora é só esperar.');
      expect(spoken, isNot(contains('..')));
    });

    test('resposta longa cabe inteira por padrão (sem cortar no meio)', () {
      // O padrão precisa cobrir uma resposta normal inteira: fala que termina
      // no meio deixa a impressão de áudio cortado.
      final reply = List<String>.filled(
        30,
        'Frase de tamanho razoável para simular uma resposta longa.',
      ).join(' ');
      final spoken = playVoiceTextForSpeech(reply);
      expect(spoken.length, greaterThan(900));
      expect(spoken, reply);
    });

    test('resposta que era só formatação não vira fala', () {
      expect(playVoiceTextForSpeech('**'), isEmpty);
      expect(playVoiceTextForSpeech('   \n\n  '), isEmpty);
    });

    test('corta no fim da frase, nunca no meio da palavra', () {
      const reply =
          'Primeira frase curta. Segunda frase que já passa do limite '
          'configurado para a fala continuar natural sem cortar palavra.';
      final spoken = playVoiceTextForSpeech(reply, maxCharacters: 40);
      expect(spoken, 'Primeira frase curta.');
      expect(spoken.endsWith('.'), isTrue);
    });

    test('sem pontuação no limite, corta no último espaço', () {
      const reply = 'uma frase sem pontuacao nenhuma que continua por muito tempo';
      final spoken = playVoiceTextForSpeech(reply, maxCharacters: 20);
      expect(spoken.split(' ').last, isNot('muit'));
      expect(reply.startsWith(spoken), isTrue);
    });
  });
}
