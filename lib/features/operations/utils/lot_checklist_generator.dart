import '../models/lot_checklist_category.dart';
import '../models/lot_checklist_item.dart';

/// Profile of the quote that feeds the checklist generation.
class LotChecklistProfile {
  const LotChecklistProfile({
    this.hasEquipment = false,
    this.hasTeam = false,
    this.hasVehicles = false,
  });

  final bool hasEquipment;
  final bool hasTeam;
  final bool hasVehicles;
}

/// Generates the initial operational checklist for a lot from the quote
/// profile. Pure domain logic — no storage, no Flutter dependency.
///
/// The generated list is only the starting point: the user can edit titles,
/// reorder, mark as done and add manual items afterwards (hybrid checklist).
abstract class LotChecklistGenerator {
  static List<LotChecklistItem> generate({
    required String lotId,
    required LotChecklistProfile profile,
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    final items = <LotChecklistItem>[];
    var order = 1;

    void add(LotChecklistCategory category, String title) {
      items.add(
        LotChecklistItem(
          id: 'generated-$order',
          lotId: lotId,
          title: title,
          category: category,
          sortOrder: order,
          isDone: false,
          createdAt: now,
        ),
      );
      order++;
    }

    if (profile.hasEquipment) {
      add(
        LotChecklistCategory.equipment,
        'Equipamentos separados e conferidos',
      );
    }
    if (profile.hasTeam) {
      add(LotChecklistCategory.team, 'Equipe confirmada');
    }
    if (profile.hasVehicles) {
      add(
        LotChecklistCategory.vehicle,
        'Veículo conferido para transporte',
      );
    }
    add(
      LotChecklistCategory.documentation,
      'Documentação do evento conferida',
    );
    add(
      LotChecklistCategory.finalCheck,
      'Conferência final antes da saída',
    );

    return List.unmodifiable(items);
  }
}
