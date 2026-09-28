import 'package:flutter_test/flutter_test.dart';

import 'package:eventpro/features/agenda/agenda_screen.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';
import 'package:eventpro/features/agenda/providers/agendapro_view_state_provider.dart';

/// PLAY FINAL v1.2 §1 — CORREÇÃO do filtro OPERAÇÃO / LIFE no caminho de dados
/// reais. A lógica não é invertida no provider central; a causa raiz era que
/// o filtro era aplicado APENAS no modo COMMERCIAL, ignorado no caminho de
/// dados reais. Este teste valida o helper [combineScopes], que agora filtra a
/// coleção combinada (reais + demo) em QUALQUER modo.
AgendaOccupancy _comm(String id, String title) {
  return AgendaOccupancy(
    id: id,
    kind: AgendaOccupancyKind.confirmed,
    title: title,
    start: DateTime(2026, 8, 8, 9),
    end: DateTime(2026, 8, 8, 10),
    scope: AgendaOccupancyScope.commercial,
  );
}

AgendaOccupancy _pers(String id, String title) {
  return AgendaOccupancy(
    id: id,
    kind: AgendaOccupancyKind.confirmed,
    title: title,
    start: DateTime(2026, 8, 8, 11),
    end: DateTime(2026, 8, 8, 12),
    scope: AgendaOccupancyScope.personal,
  );
}

void main() {
  group(
    'PLAY FINAL §1 — combineScopes (filtro OPERAÇÃO/LIFE em dados reais)',
    () {
      test(
        'OPERAÇÃO (commercial) exibe somente compromissos profissionais',
        () {
          final result = combineScopes([
            _comm('c1', 'Convenção Alfa'),
            _comm('c2', 'Lançamento Coleção'),
            _comm('c3', 'Jantar Comercial'),
            _pers('p1', 'Buscar Ana na escola'),
            _pers('p2', 'Academia'),
            _pers('p3', 'Médico'),
          ], AgendaScope.commercial);

          expect(result.length, 3);
          expect(
            result.map((o) => o.title),
            containsAll([
              'Convenção Alfa',
              'Lançamento Coleção',
              'Jantar Comercial',
            ]),
          );
          expect(
            result.any((o) => o.scope == AgendaOccupancyScope.personal),
            isFalse,
          );
        },
      );

      test('LIFE exibe a agenda completa (profissional + pessoal)', () {
        final source = [
          _comm('c1', 'Convenção Alfa'),
          _comm('c2', 'Lançamento Coleção'),
          _comm('c3', 'Jantar Comercial'),
          _pers('p1', 'Buscar Ana na escola'),
          _pers('p2', 'Academia'),
          _pers('p3', 'Médico'),
        ];

        expect(combineScopes(source, AgendaScope.life).length, 6);
      });

      test(
        'não está invertido: OPERAÇÃO nunca inclui pessoais no caminho real',
        () {
          final opera = combineScopes([
            _comm('c1', 'Convenção Alfa'),
            _pers('p1', 'Buscar Ana na escola'),
            _pers('p2', 'Academia'),
            _pers('p3', 'Médico'),
          ], AgendaScope.commercial);

          expect(opera.length, 1);
          expect(opera.single.title, 'Convenção Alfa');
        },
      );
    },
  );
}
