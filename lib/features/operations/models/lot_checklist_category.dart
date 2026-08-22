/// Grouping category of a [LotChecklistItem].
///
/// Pure Dart — no Flutter dependency. The checklist is hybrid: it is
/// generated from the quote profile (equipment/team/vehicle) and can be
/// extended/edited manually by the user.
enum LotChecklistCategory {
  equipment,
  cables,
  accessories,
  lighting,
  structure,
  documentation,
  vehicle,
  team,
  finalCheck,
}

extension LotChecklistCategoryLabels on LotChecklistCategory {
  String get label => switch (this) {
        LotChecklistCategory.equipment => 'Equipamentos',
        LotChecklistCategory.cables => 'Cabos',
        LotChecklistCategory.accessories => 'Acessórios',
        LotChecklistCategory.lighting => 'Iluminação',
        LotChecklistCategory.structure => 'Estrutura',
        LotChecklistCategory.documentation => 'Documentação',
        LotChecklistCategory.vehicle => 'Veículo',
        LotChecklistCategory.team => 'Equipe',
        LotChecklistCategory.finalCheck => 'Conferência final',
      };

  static LotChecklistCategory? fromNameOrNull(String? name) {
    if (name == null || name.isEmpty) {
      return null;
    }
    for (final value in LotChecklistCategory.values) {
      if (value.name == name) {
        return value;
      }
    }
    return null;
  }
}
