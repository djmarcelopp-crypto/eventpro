import '../models/agenda_occupancy.dart';

/// PRÓXIMOS EVENTOS — seleção PURA dos próximos compromissos.
///
/// Recebe a COLEÇÃO ATIVA da tela, já derivada pela Agenda, e devolve os
/// próximos em ordem cronológica. Não consulta banco, não cria regra de
/// negócio, não inventa dados e não persiste nada: é só filtro + ordenação de
/// APRESENTAÇÃO.
///
/// Ordenação cronológica com desempate por id — o MESMO critério já usado na
/// Agenda do Dia, para as duas visões nunca discordarem.
///
/// NOTA DE ESCOPO (deliberada): o Dashboard restringe "próximos eventos" a
/// confirmados/propostas e ignora os bloqueios manuais. Aqui o painel
/// representa os PRÓXIMOS COMPROMISSOS do operador dentro da Agenda, cuja
/// maior parte dos registros reais são blocos; aplicar o recorte do Dashboard
/// deixaria o painel vazio mesmo havendo compromissos reais no banco.
abstract class AgendaUpcomingEvents {
  /// Quantidade de compromissos exibidos no bloco. Discreto por definição: a
  /// Agenda do Dia é a protagonista; o bloco é o atalho dos próximos.
  static const int defaultLimit = 5;

  static List<AgendaOccupancy> select(
    List<AgendaOccupancy> occupancies, {
    required DateTime from,
    int limit = defaultLimit,
  }) {
    if (limit <= 0) {
      return const [];
    }
    final upcoming =
        occupancies.where((item) => !item.start.isBefore(from)).toList()
          ..sort((a, b) {
            final byStart = a.start.compareTo(b.start);
            if (byStart != 0) {
              return byStart;
            }
            return a.id.compareTo(b.id);
          });

    final bounded = upcoming.length > limit
        ? upcoming.sublist(0, limit)
        : upcoming;
    return List<AgendaOccupancy>.unmodifiable(bounded);
  }
}
