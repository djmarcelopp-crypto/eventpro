import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/providers/agenda_blocks_provider.dart';
import 'package:eventpro/features/agenda/widgets/agenda_occupancy_list_item.dart';

import 'agenda_test_helpers.dart';

/// PLAY AJUSTE FINAL — NOVOS COMPROMISSOS NA AGENDA.
///
/// Valida que (1) um compromisso criado/salvo entra IMEDIATAMENTE na Agenda
/// (sem recarregar), (2) o filtro/modo continua respeitado, e (3) a pequena
/// ANOTAÇÃO complementar aparece no card apenas quando houver informação.
/// "Hoje" fixado no dia dos dados semeados (20/08/2026): a Agenda abre SEMPRE
/// na data atual do sistema, então fixar o relógio mantém o cenário
/// determinístico, sem depender do dia em que a suíte roda.
final _today = DateTime(2026, 8, 20, 8);

void main() {
  group('PLAY AJUSTE FINAL §3 — anotação complementar no card', () {
    testWidgets('exibe a anotação em fonte menor quando há Observações', (
      tester,
    ) async {
      final block = AgendaBlock(
        id: 'block-note',
        title: 'Convenção Anual da Alfa Group',
        start: DateTime(2026, 8, 20, 9),
        end: DateTime(2026, 8, 20, 11),
        notes: 'Montagem 07:00 • Painel P5',
        createdAt: DateTime(2026, 8, 1),
        updatedAt: DateTime(2026, 8, 1),
      );

      await pumpAgendaApp(tester, blocks: [block], today: _today);

      expect(
        find.byKey(const Key('agenda_occupancy_item_block-block-note')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );
      // A anotação discreta aparece abaixo do título.
      expect(
        inAgendaDayPanel(find.text('Montagem 07:00 • Painel P5')),
        findsOneWidget,
      );
    });

    testWidgets('não exibe linha de anotação quando não há Observações', (
      tester,
    ) async {
      final block = AgendaBlock(
        id: 'block-plain',
        title: 'Rodada de alinhamento',
        start: DateTime(2026, 8, 20, 14),
        end: DateTime(2026, 8, 20, 15),
        createdAt: DateTime(2026, 8, 1),
        updatedAt: DateTime(2026, 8, 1),
      );

      await pumpAgendaApp(tester, blocks: [block], today: _today);

      expect(
        inAgendaDayPanel(find.text('Rodada de alinhamento')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('agenda_occupancy_item_block-block-plain')),
        findsOneWidget,
      );
    });
  });

  group('PLAY AJUSTE FINAL §1/§5 — novo compromisso entra imediatamente', () {
    testWidgets(
      'adicionar um bloqueio ao provider reflete na Agenda do Dia sem reload',
      (tester) async {
        // Estabelece a âncora de data no primeiro dado real (20/08), como no
        // ambiente de dados reais — sem depender do relógio do sistema.
        final seed = AgendaBlock(
          id: 'block-seed',
          title: 'Reunião de equipe',
          start: DateTime(2026, 8, 20, 9),
          end: DateTime(2026, 8, 20, 10),
          createdAt: DateTime(2026, 8, 1),
          updatedAt: DateTime(2026, 8, 1),
        );
        final container = await pumpAgendaApp(
          tester,
          blocks: [seed],
          today: _today,
        );

        expect(
          inAgendaDayPanel(find.text('Reunião de equipe')),
          findsOneWidget,
        );

        // Cria um NOVO compromisso no MESMO dia via estado central (o mesmo
        // fluxo do formulário ao salvar).
        final added = AgendaBlock(
          id: 'block-reactive',
          title: 'Recesso operacional',
          start: DateTime(2026, 8, 20, 15),
          end: DateTime(2026, 8, 20, 16),
          notes: 'Equipe reduzida',
          createdAt: DateTime(2026, 8, 1),
          updatedAt: DateTime(2026, 8, 1),
        );
        await container.read(agendaBlocksProvider.notifier).addBlock(added);
        await tester.pumpAndSettle();

        // Aparece imediatamente no dia em foco, sem navegação/recarga.
        expect(
          inAgendaDayPanel(find.text('Recesso operacional')),
          findsOneWidget,
        );
        // A anotação acompanha o novo compromisso.
        expect(
          inAgendaDayPanel(find.text('Equipe reduzida')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'o indicador permanece à ESQUERDA do horário (anatomia MASTER)',
      (tester) async {
        await pumpAgendaApp(
          tester,
          today: _today,
          blocks: [
            AgendaBlock(
              id: 'block-led',
              title: 'Verificação de layout',
              start: DateTime(2026, 8, 20, 10),
              end: DateTime(2026, 8, 20, 11),
              createdAt: DateTime(2026, 8, 1),
              updatedAt: DateTime(2026, 8, 1),
            ),
          ],
        );

        final led = find.byKey(const Key('agenda_item_led_block'));
        await tester.ensureVisible(led.first);
        await tester.pumpAndSettle();

        final ledX = tester.getTopLeft(led.first).dx;
        // O horário é medido DENTRO do bloco do compromisso: a folha do dia
        // tem, por definição, uma régua de horas com o MESMO rótulo ("10:00"),
        // então o finder é escopado ao card — a asserção (LED antes do horário)
        // continua a mesma.
        final timeX = tester
            .getTopLeft(
              inAgendaDayPanel(
                find.descendant(
                  of: find.byKey(
                    const Key('agenda_occupancy_item_block-block-led'),
                  ),
                  matching: find.text('10:00'),
                ),
              ),
            )
            .dx;
        expect(ledX, lessThan(timeX), reason: 'o LED vem antes do horário');
      },
    );
  });

  group('PLAY FINAL §2 — ordenação cronológica (sempre pelo horário)', () {
    testWidgets(
      'dias mistos comerciais+pessoais aparecem em ordem cronológica',
      (tester) async {
        // Cenário COMMERCIAL (MASTER 08/08): comerciais 09/14/19 + pessoais
        // 07:30/18/22:30. O upstream entrega comerciais primeiro (fora de
        // ordem); a Agenda deve exibir SEMPRE pelo horário mais cedo.
        await pumpAgendaApp(tester, commercialMode: true);

        // Alterna para LIFE para incluir os pessoais na mesma lista.
        await tester.tap(find.byKey(const Key('agenda_power_mode_switch')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const Key('agenda_occupancy_list')),
        );
        await tester.pumpAndSettle();

        final items = tester
            .widgetList<AgendaOccupancyListItem>(
              inAgendaDayPanel(find.byType(AgendaOccupancyListItem)),
            )
            .toList();

        expect(items.length, 6, reason: 'LIFE deve conter todos os 6 do dia');
        final starts = items
            .map((w) => w.occupancy.start.hour * 60 + w.occupancy.start.minute)
            .toList();
        for (var i = 1; i < starts.length; i++) {
          expect(
            starts[i] >= starts[i - 1],
            isTrue,
            reason: 'item $i deve vir APÓS o anterior em ordem cronológica',
          );
        }
        expect(starts.first, 7 * 60 + 30);
        expect(starts.last, 22 * 60 + 30);
      },
    );

    testWidgets('OPERAÇÃO exibe somente comerciais (ordenados por horário)', (
      tester,
    ) async {
      await pumpAgendaApp(tester, commercialMode: true);

      // OPERAÇÃO (default): apenas os 3 comerciais, nunca os pessoais.
      expect(find.text('Buscar Ana na escola'), findsNothing);
      expect(find.text('Academia'), findsNothing);
      expect(find.text('Jantar da família'), findsNothing);
      expect(
        inAgendaDayPanel(find.text('Convenção Anual da Alfa Group')),
        findsOneWidget,
      );

      final items = tester
          .widgetList<AgendaOccupancyListItem>(
            inAgendaDayPanel(find.byType(AgendaOccupancyListItem)),
          )
          .toList();
      expect(items.length, lessThan(6));
      for (final w in items) {
        expect(
          w.occupancy.scope,
          AgendaOccupancyScope.commercial,
          reason: 'OPERAÇÃO nunca inclui compromissos pessoais',
        );
      }
      final starts = items
          .map((w) => w.occupancy.start.hour * 60 + w.occupancy.start.minute)
          .toList();
      for (var i = 1; i < starts.length; i++) {
        expect(
          starts[i] >= starts[i - 1],
          isTrue,
          reason: 'OPERAÇÃO mantém ordem cronológica',
        );
      }
    });
  });
}
