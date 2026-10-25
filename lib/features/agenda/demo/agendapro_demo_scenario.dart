import '../models/agenda_occupancy.dart';

/// Reference demo scenario for AgendaPRO (PLAY 021) — reproduces exactly the
/// events shown in the acceptance image (`Generatedimage_1786120439581.png`).
///
/// These are **feature-scoped demo occupancies** (deterministic), merged into
/// the Agenda screen only while the demo environment is active. Real data is
/// never replaced outside demo mode.
class AgendaproDemoScenario {
  AgendaproDemoScenario._();

  /// Builds the reference events anchored on [today] (typically the real date
  /// the AgendaPRO screen is opened). Times are fixed (09:00 / 14:00 / 19:00).
  /// The 14:00 proposal is later flagged as a conflict by the AgendaPRO IA.
  ///
  /// PLAY 025 — o cenário ganha dois conjuntos:
  /// - [commercial] (padrão, MASTER congelada): os 3 eventos comerciais de
  ///   08/08 — exibidos no modo OPERAÇÃO e também no LIFE;
  /// - [personal] (vida pessoal): compromissos pessoais (buscar Ana, médico,
  ///   academia…) exibidos **apenas** no modo LIFE para compor a agenda
  ///   completa "Empresa + Vida Pessoal".
  static List<AgendaOccupancy> build(DateTime today) {
    return [...buildCommercial(today), ...buildPersonal(today)];
  }

  /// Conjunto COMMERCIAL da MASTER REFERENCE FINAL v1.0 (congelado) —
  /// OPERAÇÃO. Nunca misturado com DEV.
  static List<AgendaOccupancy> buildCommercial(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);

    return [
      AgendaOccupancy(
        id: 'demo-ref-0900',
        kind: AgendaOccupancyKind.confirmed,
        title: 'Convenção Anual da Alfa Group',
        start: day.add(const Duration(hours: 9)),
        end: day.add(const Duration(hours: 12)),
        venue: 'WTC Events Center',
        localAddress: 'São Paulo, SP',
      ),
      AgendaOccupancy(
        id: 'demo-ref-1400',
        kind: AgendaOccupancyKind.proposal,
        title: 'Lançamento Coleção Inverno 2026',
        start: day.add(const Duration(hours: 14)),
        end: day.add(const Duration(hours: 17)),
        venue: 'Casa Petra',
        localAddress: 'São Paulo, SP',
      ),
      AgendaOccupancy(
        id: 'demo-ref-1900',
        kind: AgendaOccupancyKind.block,
        title: 'Jantar de Confraternização – Time Comercial',
        start: day.add(const Duration(hours: 19)),
        end: day.add(const Duration(hours: 22)),
        venue: 'Restaurante Fasano',
        localAddress: 'São Paulo, SP',
      ),
    ];
  }

  /// Conjunto PERSONAL (vida pessoal) — apenas no modo LIFE. Complementa a
  /// agenda completa "Empresa + Vida Pessoal" do OPPER PRO (PLAY 025).
  static List<AgendaOccupancy> buildPersonal(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);

    return [
      AgendaOccupancy(
        id: 'demo-life-0730',
        kind: AgendaOccupancyKind.block,
        title: 'Buscar Ana na escola',
        start: day.add(const Duration(hours: 7, minutes: 30)),
        end: day.add(const Duration(hours: 8)),
        venue: 'Colégio Objetivo',
        localAddress: 'São Paulo, SP',
        scope: AgendaOccupancyScope.personal,
      ),
      AgendaOccupancy(
        id: 'demo-life-1800',
        kind: AgendaOccupancyKind.confirmed,
        title: 'Academia',
        start: day.add(const Duration(hours: 18)),
        end: day.add(const Duration(hours: 19)),
        venue: 'Smart Fit',
        localAddress: 'São Paulo, SP',
        scope: AgendaOccupancyScope.personal,
      ),
      AgendaOccupancy(
        id: 'demo-life-2230',
        kind: AgendaOccupancyKind.confirmed,
        title: 'Jantar da família',
        start: day.add(const Duration(hours: 22, minutes: 30)),
        end: day.add(const Duration(hours: 23, minutes: 45)),
        venue: 'Casa',
        localAddress: 'São Paulo, SP',
        scope: AgendaOccupancyScope.personal,
      ),
    ];
  }
}
