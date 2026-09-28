import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../demo/agendapro_demo_scenario.dart';
import '../models/agenda_occupancy.dart';

/// MASTER REFERENCE FINAL v1.0 — DATA CONGELADA do cenário COMMERCIAL.
/// Única origem de data comercial da AgendaPRO: exatamente 08/08/2026.
const commercialReferenceYear = 2026;
const commercialReferenceMonth = 8;
const commercialReferenceDay = 8;

final DateTime commercialReferenceDate = DateTime(
  commercialReferenceYear,
  commercialReferenceMonth,
  commercialReferenceDay,
);

/// True when the COMMERCIAL (MASTER REFERENCE) scenario is the source for the
/// AgendaPRO screen; false uses REAL persisted data first.
///
/// Encapsulated INSIDE the Agenda feature: enabling it here does NOT touch any
/// shared/global provider. When active, the Agenda shows EXACTLY the 3
/// reference events (Alfa Group / Casa Petra / Restaurante Fasano) on 08/08
/// and never merges with the DEV dataset (no "Casamento Ana & Pedro").
///
/// Default is [false] (REAL data first): persisted blocks/quotes are shown.
/// The MASTER remains reachable via the REAL|MASTER selector in the header.
final agendaCommercialModeProvider =
    NotifierProvider<AgendaCommercialModeNotifier, bool>(
      AgendaCommercialModeNotifier.new,
    );

class AgendaCommercialModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setCommercial(bool value) {
    state = value;
  }
}

/// Feature-scoped AgendaPRO occupancies (MASTER REFERENCE FINAL v1.0).
///
/// In COMMERCIAL mode (default for the AgendaPRO screen) it returns the locked
/// MASTER scenario anchored at 08/08/2026 — never the system clock.
final agendaproDemoOccupanciesProvider = Provider<List<AgendaOccupancy>>((ref) {
  if (ref.watch(agendaCommercialModeProvider)) {
    return AgendaproDemoScenario.build(commercialReferenceDate);
  }
  return const [];
});
