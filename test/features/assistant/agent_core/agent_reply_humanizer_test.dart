import 'package:eventpro/features/assistant/domain/agent_core/agent_reply_humanizer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AgentReplyHumanizer', () {
    test('mantém texto simples intacto', () {
      const text = 'A agenda de amanhã está livre depois das 14h.';

      expect(AgentReplyHumanizer.humanize(text), text);
    });

    test('remove negrito e código inline sem perder o conteúdo', () {
      const text = r'O **ORC-2026-0003** é o maior (`R$ 4.500,00`).';

      expect(
        AgentReplyHumanizer.humanize(text),
        r'O ORC-2026-0003 é o maior (R$ 4.500,00).',
      );
    });

    test('transforma tabela markdown em linhas de conversa', () {
      const table = '''
Temos 2 orçamentos:

| # | Orçamento | Valor |
|---|-----------|-------|
| 1 | ORC-2026-0003 | R\$ 4.500,00 |
| 2 | ORC-2026-0002 | R\$ 3.200,00 |''';

      final result = AgentReplyHumanizer.humanize(table);

      expect(result, contains('Temos 2 orçamentos:'));
      expect(result, contains('• 1 · ORC-2026-0003 · R\$ 4.500,00'));
      expect(result, contains('• 2 · ORC-2026-0002 · R\$ 3.200,00'));
      expect(result, isNot(contains('|')));
      expect(result, isNot(contains('---')));
    });

    test('remove títulos markdown e réguas horizontais', () {
      const text = '### Resumo\n\nTudo certo.\n\n---\n\nFim.';

      expect(AgentReplyHumanizer.humanize(text), 'Resumo\n\nTudo certo.\n\nFim.');
    });

    test('preserva listas com marcador do próprio modelo', () {
      const text = '• Palco\n• Som\n• Iluminação';

      expect(AgentReplyHumanizer.humanize(text), text);
    });

    test('texto vazio continua vazio', () {
      expect(AgentReplyHumanizer.humanize('   '), '');
    });
  });
}
