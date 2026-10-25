import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_message.dart';
import 'package:eventpro/features/assistant/domain/model_provider/assistant_model_role.dart';
import 'package:eventpro/features/assistant/domain/play_model_context/play_model_context.dart';
import 'package:eventpro/features/assistant/domain/play_module_query/play_module_query.dart';
import 'package:eventpro/features/assistant/services/local_play_model_request_builder.dart';

const _selection = PlayModelContextSelection(
  entries: [
    PlayModelContextEntry(
      module: PlayModule.agenda,
      displayName: 'Montagem Festa',
      attributes: {'title': 'Montagem Festa', 'kind': 'montagem'},
    ),
    PlayModelContextEntry(
      module: PlayModule.quote,
      displayName: 'ORC-2026-0001',
      attributes: {'number': 'ORC-2026-0001', 'status': 'approved'},
    ),
  ],
);

const _emptySelection = PlayModelContextSelection();

void main() {
  const builder = LocalPlayModelRequestBuilder();

  group('C5.3 LocalPlayModelRequestBuilder', () {
    test('1. monta mensagens system + user com contexto serializado', () {
      final request = builder.build(
        sourceText: 'Qual a próxima montagem?',
        selection: _selection,
      );

      expect(request.messages, hasLength(2));
      expect(request.messages.first.role, AssistantModelRole.system);
      expect(
        request.messages.first.content,
        contains('assistente de inteligência artificial do OPPER PRO'),
      );
      expect(request.messages.last.role, AssistantModelRole.user);
      final user = request.messages.last.content;
      expect(user, contains('Contexto do OPPER PRO:'));
      expect(user, contains('- Montagem Festa'));
      expect(user, contains('title: Montagem Festa'));
      expect(user, contains('- ORC-2026-0001'));
      expect(user, contains('Pergunta do usuário: Qual a próxima montagem?'));
    });

    test('2. seleção vazia serializa aviso honesto sem inventar dados', () {
      final request = builder.build(
        sourceText: 'Olá',
        selection: _emptySelection,
      );
      expect(request.messages, hasLength(2));
      final user = request.messages.last.content;
      expect(user, contains('nenhuma consulta foi executada'));
      expect(user, contains('Pergunta do usuário: Olá'));
    });

    test('3. contexto truncado sinaliza aviso explícito', () {
      final request = builder.build(
        sourceText: 'O que tenho?',
        selection: PlayModelContextSelection(
          entries: _selection.entries,
          truncatedRecords: true,
        ),
      );
      expect(
        request.messages.last.content,
        contains('contexto truncado para caber na janela'),
      );
    });

    test('4. modelId/temperature/maxTokens repassados ao request', () {
      final request = builder.build(
        sourceText: 'Olá',
        selection: _emptySelection,
        modelId: 'deepseek-chat',
        temperature: 0.2,
        maxTokens: 256,
      );
      expect(request.modelId, 'deepseek-chat');
      expect(request.temperature, 0.2);
      expect(request.maxTokens, 256);
      expect(request.jsonMode, isFalse);
    });

    test('5. a serialização de uma seleção allowlisted nunca contém PII', () {
      final request = builder.build(
        sourceText: 'consulta',
        selection: _selection,
      );
      final user = request.messages.last.content;
      for (final pii in [
        'cpf',
        'cnpj',
        'phone',
        'whatsApp',
        'email',
        'localAddress',
        'notes',
        'internalMargin',
        'supplierName',
      ]) {
        expect(user, isNot(contains(pii)));
      }
    });

    test('6. request é imutável (messages unmodifiable)', () {
      final request = builder.build(
        sourceText: 'Olá',
        selection: _emptySelection,
      );
      expect(
        () => request.messages.add(
          const AssistantModelMessage(
            role: AssistantModelRole.user,
            content: 'x',
          ),
        ),
        throwsUnsupportedError,
      );
    });

    test(
      '7. C5.9 consulta executada sem registros serializa estado queried/0',
      () {
        final request = builder.build(
          sourceText: 'Tenho algum evento amanhã?',
          selection: PlayModelContextSelection(
            moduleStates: [
              PlayModelContextModuleState(
                module: PlayModule.agenda,
                state: PlayModuleQuerySemanticState.queriedEmpty,
                windowFrom: _day(2026, 8, 26),
                windowTo: _day(2026, 8, 26),
              ),
            ],
            queryLabel: 'amanhã',
          ),
        );
        final user = request.messages.last.content;
        expect(user, contains('- módulo: Agenda'));
        expect(user, contains('status: queried'));
        expect(user, contains('registros: 0'));
        expect(
          user,
          contains('Nenhum registro cadastrado para esta consulta.'),
        );
        expect(user, isNot(contains('sem resultados para esta consulta')));
        expect(user, isNot(contains('não tenho acesso')));
      },
    );

    test('8. C5.9 consulta com dados serializa estado queried + registros', () {
      final request = builder.build(
        sourceText: 'Como está minha agenda esta semana?',
        selection: PlayModelContextSelection(
          moduleStates: [
            PlayModelContextModuleState(
              module: PlayModule.agenda,
              state: PlayModuleQuerySemanticState.queriedFound,
              records: 2,
            ),
          ],
          entries: [
            PlayModelContextEntry(
              module: PlayModule.agenda,
              displayName: 'Montagem Festa',
              attributes: {'title': 'Montagem Festa'},
            ),
          ],
          queryLabel: 'esta semana',
        ),
      );
      final user = request.messages.last.content;
      expect(user, contains('- módulo: Agenda'));
      expect(user, contains('status: queried'));
      expect(user, contains('registros: 2'));
      expect(user, contains('- Montagem Festa'));
    });

    test('9. C5.9 capability ausente serializa capability_missing', () {
      final request = builder.build(
        sourceText: 'Tenho equipamento disponível?',
        selection: PlayModelContextSelection(
          moduleStates: [
            PlayModelContextModuleState(
              module: PlayModule.equipment,
              state: PlayModuleQuerySemanticState.capabilityMissing,
            ),
          ],
        ),
      );
      final user = request.messages.last.content;
      expect(user, contains('status: capability_missing'));
      expect(user, contains('ainda não possui leitura estruturada habilitada'));
    });

    test(
      '10. C5.9 erro de consulta serializa mensagem genérica sem detalhes',
      () {
        final request = builder.build(
          sourceText: 'Consulta',
          selection: PlayModelContextSelection(
            moduleStates: [
              PlayModelContextModuleState(
                module: PlayModule.agenda,
                state: PlayModuleQuerySemanticState.queryError,
              ),
            ],
          ),
        );
        final user = request.messages.last.content;
        expect(user, contains('status: error'));
        expect(user, contains('Não foi possível concluir a consulta'));
        expect(user, isNot(contains('stack')));
        expect(user, isNot(contains('http')));
        expect(user, isNot(contains('exception')));
      },
    );

    test('11. system prompt C5.9 ensina os 4 estados e veracidade', () {
      final prompt = LocalPlayModelRequestBuilder.systemPrompt;
      expect(prompt, contains('registros > 0'));
      expect(prompt, contains('não encontrei nenhum evento cadastrado'));
      expect(prompt, contains('capability_missing'));
      expect(prompt.toLowerCase(), contains('nunca invente dados'));
    });
  });
}

DateTime _day(int year, int month, int day) => DateTime(year, month, day);
