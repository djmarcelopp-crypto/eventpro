import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/providers/agendapro_demo_provider.dart';

import 'agenda_test_helpers.dart';

/// Regressão do bug "Agenda Pro não mostra compromisso" (HOTFIX).
///
/// CAUSA (comprovada por investigação): com `agendaCommercialModeProvider`
/// hardcoded em `true`, a Agenda exibia sempre o cenário MASTER demonstrativo
/// (08/08) e ignorava os blocos reais persistidos — embora o registro fosse
/// criado no banco e o toast "Bloqueio criado com sucesso" aparecesse.
///
/// A correção torna a fonte de dados REAL por default (`false`) e expõe um
/// seletor `REAL | MASTER` no header.
void main() {
  group('FONTE REAL (default) — bloco persistido aparece', () {
    testWidgets('bloco criado para dia próximo aparece na Agenda do Dia', (
      tester,
    ) async {
      // "Hoje" = 31/08 (como no relato). O bloco foi criado com start 01/09.
      final seed = AgendaBlock(
        id: 'real-block',
        title: 'ZEBU',
        start: DateTime(2026, 9, 1, 18, 0),
        end: DateTime(2026, 9, 1, 23, 0),
        createdAt: DateTime(2026, 8, 31, 22, 36),
        updatedAt: DateTime(2026, 8, 31, 22, 36),
      );
      // A Agenda abre na DATA ATUAL do sistema; fixamos "hoje" no dia do dado
      // semeado para o teste ser determinístico (não depende do dia da suíte).
      final container = await pumpAgendaApp(
        tester,
        blocks: [seed],
        commercialMode: false,
        settleAfterPump: true,
        today: DateTime(2026, 9, 1, 12),
      );

      // Com fonte REAL, a Agenda ancora no PRIMEIRO dado real (01/09) e exibe
      // o bloco. `agendaCommercialModeProvider` deve ser false por default.
      expect(
        container.read(agendaCommercialModeProvider),
        isFalse,
        reason: 'default da fonte deve ser REAL',
      );
      expect(inAgendaDayPanel(find.text('ZEBU')), findsOneWidget);
    });
  });

  group('SEGMENTED REAL | MASTER — mudança de fonte', () {
    testWidgets('de REAL para MASTER mostra o cenário congelado 08/08', (
      tester,
    ) async {
      final seed = AgendaBlock(
        id: 'real-block',
        title: 'ZEBU',
        start: DateTime(2026, 9, 1, 18, 0),
        end: DateTime(2026, 9, 1, 23, 0),
        createdAt: DateTime(2026, 8, 31),
        updatedAt: DateTime(2026, 8, 31),
      );
      final container = await pumpAgendaApp(
        tester,
        blocks: [seed],
        commercialMode: false,
        today: DateTime(2026, 9, 1, 12),
      );

      // Em REAL o bloco aparece.
      expect(inAgendaDayPanel(find.text('ZEBU')), findsOneWidget);
      expect(find.byKey(const Key('agenda_source_real')), findsOneWidget);

      // Alterna para MASTER.
      await tester.tap(find.byKey(const Key('agenda_source_master')));
      await tester.pumpAndSettle();

      // MASTER ativa: provider true e bloco real desaparece.
      expect(container.read(agendaCommercialModeProvider), isTrue);
      expect(inAgendaDayPanel(find.text('ZEBU')), findsNothing);

      // Volta para REAL.
      await tester.tap(find.byKey(const Key('agenda_source_real')));
      await tester.pumpAndSettle();
      expect(container.read(agendaCommercialModeProvider), isFalse);
      expect(inAgendaDayPanel(find.text('ZEBU')), findsOneWidget);
    });
  });

  group('CONTADORES OPERAÇÃO/LIFE — fonte combinada (fix mínima)', () {
    testWidgets('em REAL, contadores refletem os compromissos do dia', (
      tester,
    ) async {
      final now = DateTime(2026, 8, 31);
      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 1, 12),
        blocks: [
          AgendaBlock(
            id: 'b1',
            title: 'Busca Isabella na Escola',
            start: DateTime(2026, 9, 1, 11, 10),
            end: DateTime(2026, 9, 1, 11, 15),
            createdAt: now,
            updatedAt: now,
          ),
          AgendaBlock(
            id: 'b2',
            title: 'Leilão de Gado Zebu Leiloes',
            start: DateTime(2026, 9, 1, 18, 0),
            end: DateTime(2026, 9, 1, 23, 0),
            createdAt: now,
            updatedAt: now,
          ),
        ],
        commercialMode: false, // REAL (default)
      );

      // Os 2 compromissos comerciais aparecem na lista do dia.
      expect(
        inAgendaDayPanel(find.text('Busca Isabella na Escola')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Leilão de Gado Zebu Leiloes')),
        findsOneWidget,
      );

      // Contadores devem refletir 2 compromissos comerciais (OPERAÇÃO e LIFE).
      expect(find.text('OPERAÇÃO (2)'), findsOneWidget);
      expect(find.text('LIFE (2)'), findsOneWidget);
    });

    testWidgets('scope definido na criação separa OPERAÇÃO e LIFE', (
      tester,
    ) async {
      final now = DateTime(2026, 8, 31);
      await pumpAgendaApp(
        tester,
        today: DateTime(2026, 9, 1, 12),
        blocks: [
          AgendaBlock(
            id: 'b1',
            title: 'Leilão de Gado Zebu',
            start: DateTime(2026, 9, 1, 18, 0),
            end: DateTime(2026, 9, 1, 23, 0),
            createdAt: now,
            updatedAt: now,
            scope: AgendaOccupancyScope.commercial,
          ),
          AgendaBlock(
            id: 'b2',
            title: 'Busca Isabella na Escola',
            start: DateTime(2026, 9, 1, 11, 10),
            end: DateTime(2026, 9, 1, 11, 15),
            createdAt: now,
            updatedAt: now,
            scope: AgendaOccupancyScope.personal,
          ),
        ],
        commercialMode: false,
      );

      // Em OPERAÇÃO (default), o item pessoal é filtrado: só o comercial no dia.
      expect(
        inAgendaDayPanel(find.text('Leilão de Gado Zebu')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Busca Isabella na Escola')),
        findsNothing,
      );

      // Contadores: OPERAÇÃO conta só comerciais (1); LIFE conta todos (2).
      expect(find.text('OPERAÇÃO (1)'), findsOneWidget);
      expect(find.text('LIFE (2)'), findsOneWidget);

      // Alterna para LIFE: o item pessoal passa a aparecer.
      await tester.tap(find.byKey(const Key('agenda_power_mode_switch')));
      await tester.pumpAndSettle();
      expect(
        inAgendaDayPanel(find.text('Busca Isabella na Escola')),
        findsOneWidget,
      );
      expect(
        inAgendaDayPanel(find.text('Leilão de Gado Zebu')),
        findsOneWidget,
      );
    });

    testWidgets('fromBlock preserva o scope do bloco', (tester) async {
      final commercial = AgendaOccupancy.fromBlock(
        AgendaBlock(
          id: 'c',
          title: 'Comercial',
          start: DateTime(2026, 9, 1),
          end: DateTime(2026, 9, 1),
          createdAt: DateTime(2026, 8, 31),
          updatedAt: DateTime(2026, 8, 31),
          scope: AgendaOccupancyScope.commercial,
        ),
      );
      final personal = AgendaOccupancy.fromBlock(
        AgendaBlock(
          id: 'p',
          title: 'Pessoal',
          start: DateTime(2026, 9, 1),
          end: DateTime(2026, 9, 1),
          createdAt: DateTime(2026, 8, 31),
          updatedAt: DateTime(2026, 8, 31),
          scope: AgendaOccupancyScope.personal,
        ),
      );
      expect(commercial.scope, AgendaOccupancyScope.commercial);
      expect(personal.scope, AgendaOccupancyScope.personal);
      await tester.pump();
    });
  });
}
