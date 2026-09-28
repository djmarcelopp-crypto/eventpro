/// Fotografia congelada dos dados do evento no momento da criação de um
/// contrato (1:1 com o contrato).
///
/// O orçamento continua sendo a fonte de verdade dos dados do evento. O
/// contrato, porém, precisa ser estável: depois de enviado ou assinado, seu
/// conteúdo não pode mudar porque o orçamento mudou. Este snapshot é gravado
/// uma única vez — na criação do contrato — e nunca é atualizado.
///
/// Escopo restrito aos dados do evento. Informações comerciais (itens, valores,
/// condições de pagamento) não fazem parte desta fotografia e continuam vindo
/// do orçamento.
class ContractEventSnapshot {
  const ContractEventSnapshot({
    required this.contractId,
    this.name,
    this.type,
    this.date,
    this.startTime,
    this.endTime,
    this.venueName,
    this.addressSummary,
    this.guestCount,
    this.honoreeName,
    required this.frozenAt,
  });

  /// Contrato dono desta fotografia.
  final String contractId;

  final String? name;
  final String? type;
  final DateTime? date;
  final String? startTime;
  final String? endTime;
  final String? venueName;
  final String? addressSummary;
  final int? guestCount;

  /// Nome do homenageado do evento (aniversariante, debutante, formando…).
  ///
  /// Campo deliberadamente genérico: a estrutura continua sendo "Dados do
  /// Evento" e não fecha a porta para outros tipos de homenagem no futuro.
  final String? honoreeName;

  /// Quando esta fotografia foi tirada. Para contratos anteriores à migração
  /// v33, equivale ao `generatedAt` (ou `createdAt`) do contrato.
  final DateTime frozenAt;

  ContractEventSnapshot copyWith({
    String? contractId,
    String? name,
    String? type,
    DateTime? date,
    String? startTime,
    String? endTime,
    String? venueName,
    String? addressSummary,
    int? guestCount,
    String? honoreeName,
    DateTime? frozenAt,
    bool clearName = false,
    bool clearType = false,
    bool clearDate = false,
    bool clearStartTime = false,
    bool clearEndTime = false,
    bool clearVenueName = false,
    bool clearAddressSummary = false,
    bool clearGuestCount = false,
    bool clearHonoreeName = false,
  }) {
    return ContractEventSnapshot(
      contractId: contractId ?? this.contractId,
      name: clearName ? null : (name ?? this.name),
      type: clearType ? null : (type ?? this.type),
      date: clearDate ? null : (date ?? this.date),
      startTime: clearStartTime ? null : (startTime ?? this.startTime),
      endTime: clearEndTime ? null : (endTime ?? this.endTime),
      venueName: clearVenueName ? null : (venueName ?? this.venueName),
      addressSummary: clearAddressSummary
          ? null
          : (addressSummary ?? this.addressSummary),
      guestCount: clearGuestCount ? null : (guestCount ?? this.guestCount),
      honoreeName: clearHonoreeName
          ? null
          : (honoreeName ?? this.honoreeName),
      frozenAt: frozenAt ?? this.frozenAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ContractEventSnapshot &&
            other.contractId == contractId &&
            other.name == name &&
            other.type == type &&
            other.date == date &&
            other.startTime == startTime &&
            other.endTime == endTime &&
            other.venueName == venueName &&
            other.addressSummary == addressSummary &&
            other.guestCount == guestCount &&
            other.honoreeName == honoreeName &&
            other.frozenAt == frozenAt;
  }

  @override
  int get hashCode => Object.hash(
    contractId,
    name,
    type,
    date,
    startTime,
    endTime,
    venueName,
    addressSummary,
    guestCount,
    honoreeName,
    frozenAt,
  );
}
