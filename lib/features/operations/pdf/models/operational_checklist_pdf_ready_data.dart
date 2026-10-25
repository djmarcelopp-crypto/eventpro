import 'dart:typed_data';

/// Dados reais prontos para a geração do PDF operacional do checklist.
///
/// Tudo vem do [OperationalLot] e dos seus filhos persistidos (snapshots).
/// Nenhum dado fictício é inserido aqui — o PDF é uma fotografia do estado
/// atual do lote no momento da geração.
class OperationalChecklistPdfData {
  const OperationalChecklistPdfData({
    required this.lotNumber,
    required this.statusLabel,
    required this.eventName,
    required this.clientName,
    required this.eventDate,
    required this.eventEndDate,
    required this.venueName,
    required this.responsibleName,
    required this.lotNotes,
    required this.progress,
    required this.equipmentItems,
    required this.checklistGroups,
    required this.pendingItems,
    required this.teamMembers,
    required this.vehicles,
    required this.movements,
    this.eventProLogo,
  });

  final String lotNumber;
  final String statusLabel;

  final String? eventName;
  final String? clientName;
  final DateTime? eventDate;

  /// Data final do evento (v35), exibida como faixa com [eventDate] quando cai
  /// em dia diferente. `null` para evento de um dia e para lote anterior à v35.
  final DateTime? eventEndDate;
  final String? venueName;
  final String? responsibleName;

  /// Observações do próprio lote (exibidas na área de observações).
  final String? lotNotes;

  /// Resumo operacional compacto — valores já derivados pelo domínio
  /// ([OperationalLotProgress] + contagens de equipe/veículos).
  final OperationalChecklistPdfProgress progress;

  final List<OperationalChecklistPdfEquipmentItem> equipmentItems;

  /// Checklist agrupado por categoria (ordem persistida preservada).
  final List<OperationalChecklistPdfChecklistGroup> checklistGroups;

  /// Pendências operacionais reais (vazia ⇒ "OPERAÇÃO PRONTA").
  final List<String> pendingItems;

  final List<OperationalChecklistPdfTeamMember> teamMembers;
  final List<OperationalChecklistPdfVehicle> vehicles;
  final List<OperationalChecklistPdfMovement> movements;

  /// Logo oficial OPPER PRO (identidade do rodapé/cabeçalho do documento).
  final Uint8List? eventProLogo;
}

/// Resumo operacional compacto exibido no topo do documento.
class OperationalChecklistPdfProgress {
  const OperationalChecklistPdfProgress({
    required this.equipmentSeparated,
    required this.equipmentTotal,
    required this.teamCount,
    required this.vehiclesCount,
    required this.checklistDone,
    required this.checklistTotal,
    required this.overallPercent,
  });

  final int equipmentSeparated;
  final int equipmentTotal;
  final int teamCount;
  final int vehiclesCount;
  final int checklistDone;
  final int checklistTotal;
  final int overallPercent;
}

/// Linha da tabela "EQUIPAMENTOS PARA SEPARAÇÃO".
class OperationalChecklistPdfEquipmentItem {
  const OperationalChecklistPdfEquipmentItem({
    required this.name,
    required this.plannedQuantity,
    required this.separatedQuantity,
    required this.checkedQuantity,
    required this.departureQuantity,
    required this.returnQuantity,
  });

  final String name;
  final int plannedQuantity;
  final int separatedQuantity;
  final int checkedQuantity;
  final int departureQuantity;
  final int returnQuantity;
}

/// Grupo de itens do checklist por categoria.
class OperationalChecklistPdfChecklistGroup {
  const OperationalChecklistPdfChecklistGroup({
    required this.categoryLabel,
    required this.items,
  });

  final String categoryLabel;
  final List<OperationalChecklistPdfChecklistEntry> items;
}

class OperationalChecklistPdfChecklistEntry {
  const OperationalChecklistPdfChecklistEntry({
    required this.title,
    required this.isDone,
  });

  final String title;
  final bool isDone;
}

/// Linha da tabela "EQUIPE" — snapshot do lote.
class OperationalChecklistPdfTeamMember {
  const OperationalChecklistPdfTeamMember({
    required this.name,
    required this.roleName,
    required this.dailyRateCents,
    required this.professionalRating,
    required this.isResponsible,
  });

  final String name;
  final String roleName;
  final int dailyRateCents;

  /// Avaliação profissional 1–5 ou `null` quando não avaliado.
  final int? professionalRating;
  final bool isResponsible;
}

/// Linha da tabela "VEÍCULOS" — snapshot do lote.
class OperationalChecklistPdfVehicle {
  const OperationalChecklistPdfVehicle({
    required this.vehicleName,
    required this.plate,
    required this.driverName,
    required this.plannedDepartureAt,
    required this.plannedReturnAt,
  });

  final String vehicleName;
  final String plate;

  /// Nome do motorista (snapshot da equipe do lote), quando houver.
  final String? driverName;
  final DateTime? plannedDepartureAt;
  final DateTime? plannedReturnAt;
}

/// Registro da "MOVIMENTAÇÃO OPERACIONAL" — histórico existente do lote.
class OperationalChecklistPdfMovement {
  const OperationalChecklistPdfMovement({
    required this.kindLabel,
    required this.occurredAt,
    required this.vehiclePlate,
    required this.responsibleName,
    required this.notes,
  });

  final String kindLabel;
  final DateTime occurredAt;
  final String? vehiclePlate;
  final String? responsibleName;
  final String? notes;
}
