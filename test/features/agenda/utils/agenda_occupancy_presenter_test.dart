// AGENDA — RÓTULO E COR DE CADA ESTADO.
//
// A cor exibida precisa representar o estado verdadeiro do registro. Os três
// estados vindos de orçamento (proposta/confirmado) e os dois estados de
// registro independente (evento/bloqueio) têm cores distintas e NÃO são
// intercambiáveis: um evento nunca é pintado de cinza (bloqueio) nem de verde
// (orçamento aprovado).
import 'package:eventpro/features/agenda/agendapro_tokens.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/utils/agenda_occupancy_presenter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AgendaOccupancyKindPresentation', () {
    test('cada estado tem rótulo próprio — evento não é bloqueio', () {
      expect(AgendaOccupancyKind.proposal.label, 'Proposta');
      expect(AgendaOccupancyKind.confirmed.label, 'Confirmado');
      expect(AgendaOccupancyKind.event.label, 'Evento');
      expect(AgendaOccupancyKind.block.label, 'Bloqueio');
    });

    test('evento usa o azul oficial (#0A84FF)', () {
      expect(
        AgendaOccupancyKind.event.color,
        const Color(0xFF0A84FF),
      );
      expect(
        AgendaOccupancyKind.event.color,
        AgendaProTokens.statusCardEvent,
      );
    });

    test('cores são exatamente as dos tokens (fonte única de verdade)', () {
      // Impede a reintrodução de paletas duplicadas na tela (existia uma cópia
      // das três cores em `agenda_screen.dart`).
      expect(
        AgendaOccupancyKind.confirmed.color,
        AgendaProTokens.statusCardConfirmed,
      );
      expect(
        AgendaOccupancyKind.proposal.color,
        AgendaProTokens.statusCardProposal,
      );
      expect(
        AgendaOccupancyKind.event.color,
        AgendaProTokens.statusCardEvent,
      );
      expect(
        AgendaOccupancyKind.block.color,
        AgendaProTokens.statusCardBlock,
      );
    });

    test('as quatro cores são distintas entre si', () {
      final colors = AgendaOccupancyKind.values
          .map((kind) => kind.color)
          .toSet();
      expect(colors, hasLength(AgendaOccupancyKind.values.length));
    });

    test('evento não é confundido com confirmado nem com bloqueio', () {
      expect(
        AgendaOccupancyKind.event.color,
        isNot(AgendaOccupancyKind.confirmed.color),
      );
      expect(
        AgendaOccupancyKind.event.color,
        isNot(AgendaOccupancyKind.block.color),
      );
      expect(
        AgendaOccupancyKind.event.label,
        isNot(AgendaOccupancyKind.block.label),
      );
    });
  });
}
