import 'package:eventpro/features/assistant/services/agent_core/agent_erp_write_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const parser = AgentErpWriteParser();

  group('FASE 3 — parser estrutural de escrita (dentro do cérebro)', () {
    test('"crie um cliente chamado João da Silva" → create_client(name)', () {
      final intent = parser.parse('DJ, crie um cliente chamado João da Silva.');

      expect(intent, isNotNull);
      expect(intent!.tool, AgentErpWriteParser.createClientTool);
      expect(intent.arguments['name'], 'João da Silva');
    });

    test('criação sem nome não inventa valor', () {
      final intent = parser.parse('cria um cliente novo');

      expect(intent!.tool, AgentErpWriteParser.createClientTool);
      expect(intent.arguments.containsKey('name'), isFalse);
    });

    test('"atualiza o telefone do João para 16999999999" → update_client', () {
      final intent = parser.parse(
        'DJ, atualiza o telefone do João para 16999999999.',
      );

      expect(intent!.tool, AgentErpWriteParser.updateClientTool);
      expect(intent.arguments['clientNameContains'], 'João');
      expect(intent.arguments['phone'], '16999999999');
    });

    test('atualização de e-mail', () {
      final intent = parser.parse(
        'atualiza o e-mail do João para joao@teste.com',
      );

      expect(intent!.tool, AgentErpWriteParser.updateClientTool);
      expect(intent.arguments['email'], 'joao@teste.com');
    });

    test('atualização de WhatsApp com o prefixo do país', () {
      final intent = parser.parse(
        'muda o whatsapp da Maria para 5516988887777',
      );

      expect(intent!.tool, AgentErpWriteParser.updateClientTool);
      expect(intent.arguments['whatsApp'], '5516988887777');
    });

    test('"coloca o equipamento X em manutenção" → update_equipment', () {
      final intent = parser.parse(
        'coloca o equipamento Caixa de Som em manutenção',
      );

      expect(intent!.tool, AgentErpWriteParser.updateEquipmentTool);
      expect(intent.arguments['equipmentNameContains'], 'Caixa de Som');
      expect(intent.arguments['status'], 'maintenance');
    });

    test('quantidade do estoque', () {
      final intent = parser.parse(
        'muda a quantidade do equipamento Caixa de Som para 10',
      );

      expect(intent!.tool, AgentErpWriteParser.updateEquipmentTool);
      expect(intent.arguments['totalQuantity'], 10);
    });

    test('"cria um evento para o cliente João" NÃO é criação de cliente', () {
      expect(parser.parse('cria um evento para o cliente João'), isNull);
    });

    test('pergunta sobre clientes não é uma escrita', () {
      expect(parser.parse('quais clientes eu tenho?'), isNull);
    });

    test('atualizar o estoque sem dizer o que não é uma escrita', () {
      expect(parser.parse('quanto custa atualizar o estoque?'), isNull);
    });

    test('conversa social não é uma escrita', () {
      expect(parser.parse('oi, tudo bem?'), isNull);
      expect(parser.parse('obrigado!'), isNull);
    });
  });

  group('FASE 3 — nome "solto" (preenchimento de slot entre turnos)', () {
    test('um nome simples é aceito', () {
      expect(AgentErpWriteParser.extractBareName('João da Silva'), 'João da Silva');
    });

    test('perguntas e confirmações não são nomes', () {
      expect(AgentErpWriteParser.extractBareName('sim'), isNull);
      expect(AgentErpWriteParser.extractBareName('o que tenho amanhã'), isNull);
      expect(
        AgentErpWriteParser.extractBareName('tem algum evento amanhã?'),
        isNull,
      );
      expect(AgentErpWriteParser.extractBareName('qual o faturamento'), isNull);
    });
  });
}
