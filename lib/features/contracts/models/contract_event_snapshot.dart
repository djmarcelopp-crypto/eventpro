import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';

import 'contract_event_day_time.dart';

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
    this.endDate,
    this.startTime,
    this.endTime,
    this.venueName,
    this.addressSummary,
    this.guestCount,
    this.honoreeName,
    this.dayTimesMode,
    this.dayTimes = const [],
    required this.frozenAt,
  });

  /// Contrato dono desta fotografia.
  final String contractId;

  final String? name;
  final String? type;
  final DateTime? date;

  /// Data final do evento, congelada na criação do contrato (v34). `null`
  /// significa evento de um único dia — o estado de toda fotografia criada
  /// antes da v34, que permanece intocada.
  final DateTime? endDate;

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

  /// Forma temporal congelada do evento (v36). `null` =
  /// [EventDayTimesMode.continuous], o intervalo contínuo de ponta a ponta —
  /// o estado de toda fotografia tirada antes da v36, que permanece intocada.
  final EventDayTimesMode? dayTimesMode;

  /// Horários por dia congelados junto com o contrato (v36). Vazio por padrão
  /// e vazio em toda fotografia anterior à v36. Ver a regra de resolução campo
  /// a campo em [ContractEventDayTime].
  final List<ContractEventDayTime> dayTimes;

  /// Quando esta fotografia foi tirada. Para contratos anteriores à migração
  /// v33, equivale ao `generatedAt` (ou `createdAt`) do contrato.
  final DateTime frozenAt;

  /// `true` quando o evento congelado ocupa mais de um dia. Única condição em
  /// que a faixa "data inicial a data final" é exibida no contrato.
  bool get isMultiDay {
    final start = date;
    final end = endDate;
    if (start == null || end == null) {
      return false;
    }
    return start.year != end.year ||
        start.month != end.month ||
        start.day != end.day;
  }

  ContractEventSnapshot copyWith({
    String? contractId,
    String? name,
    String? type,
    DateTime? date,
    DateTime? endDate,
    String? startTime,
    String? endTime,
    String? venueName,
    String? addressSummary,
    int? guestCount,
    String? honoreeName,
    EventDayTimesMode? dayTimesMode,
    List<ContractEventDayTime>? dayTimes,
    DateTime? frozenAt,
    bool clearName = false,
    bool clearType = false,
    bool clearDate = false,
    bool clearEndDate = false,
    bool clearStartTime = false,
    bool clearEndTime = false,
    bool clearVenueName = false,
    bool clearAddressSummary = false,
    bool clearGuestCount = false,
    bool clearHonoreeName = false,
    bool clearDayTimesMode = false,
    bool clearDayTimes = false,
  }) {
    return ContractEventSnapshot(
      contractId: contractId ?? this.contractId,
      name: clearName ? null : (name ?? this.name),
      type: clearType ? null : (type ?? this.type),
      date: clearDate ? null : (date ?? this.date),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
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
      dayTimesMode: clearDayTimesMode
          ? null
          : (dayTimesMode ?? this.dayTimesMode),
      dayTimes: clearDayTimes ? const [] : (dayTimes ?? this.dayTimes),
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
            other.endDate == endDate &&
            other.startTime == startTime &&
            other.endTime == endTime &&
            other.venueName == venueName &&
            other.addressSummary == addressSummary &&
            other.guestCount == guestCount &&
            other.honoreeName == honoreeName &&
            other.dayTimesMode == dayTimesMode &&
            _sameDayTimes(other.dayTimes, dayTimes) &&
            other.frozenAt == frozenAt;
  }

  /// Comparação de conteúdo: duas fotografias são iguais quando descrevem os
  /// mesmos dias com os mesmos horários, na mesma ordem. Comparar identidade de
  /// lista marcaria como diferentes duas fotografias idênticas vindas de
  /// leituras distintas do banco.
  static bool _sameDayTimes(
    List<ContractEventDayTime> a,
    List<ContractEventDayTime> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    contractId,
    name,
    type,
    date,
    endDate,
    startTime,
    endTime,
    venueName,
    addressSummary,
    guestCount,
    honoreeName,
    frozenAt,
    dayTimesMode,
    Object.hashAll(dayTimes),
  );
}
