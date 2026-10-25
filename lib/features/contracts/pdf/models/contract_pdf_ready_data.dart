import 'dart:typed_data';

import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';

import '../../models/contract_event_day_time.dart';

/// Dados reais prontos para a geração do PDF do contrato.
///
/// Todas as informações vêm do OPPER PRO (contrato + orçamento + snapshots +
/// perfil da empresa). Nenhum dado fictício é inserido aqui.
class ContractPdfReadyData {
  const ContractPdfReadyData({
    required this.contractNumber,
    required this.contractStatusLabel,
    required this.contractNotes,
    required this.contractId,
    required this.company,
    required this.client,
    required this.event,
    required this.originQuoteNumber,
    required this.quoteRevision,
    required this.totalCents,
    required this.paymentTerms,
    required this.services,
    required this.clauses,
    required this.verificationCode,
    this.generatedAt,
    this.companyLogo,
    this.quoteResponsibleName,
  });

  final String contractNumber;
  final String contractStatusLabel;
  final String contractNotes;
  final String contractId;

  final ContractPdfParty company;
  final ContractPdfParty client;
  final ContractPdfEventData event;

  final String? originQuoteNumber;
  final int quoteRevision;
  final int totalCents;
  final String? paymentTerms;
  final String? quoteResponsibleName;

  final List<ContractPdfServiceItem> services;
  final List<ContractPdfClause> clauses;

  /// Código de verificação impresso como QR Code (dados reais do contrato).
  final String verificationCode;

  final DateTime? generatedAt;
  final Uint8List? companyLogo;
}

class ContractPdfParty {
  const ContractPdfParty({
    required this.displayName,
    this.legalName,
    this.document,
    this.address,
    this.contact,
    this.legalRepresentative,
    this.legalRepresentativeRole,
  });

  final String displayName;
  final String? legalName;
  final String? document;
  final String? address;
  final String? contact;

  /// Nome do representante legal (aplicável à contratada/empresa).
  final String? legalRepresentative;
  final String? legalRepresentativeRole;
}

class ContractPdfEventData {
  const ContractPdfEventData({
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
  });

  final String? name;
  final String? type;
  final DateTime? date;

  /// Data final congelada do evento (v34). `null` = evento de um único dia —
  /// inclusive toda fotografia congelada antes da v34.
  final DateTime? endDate;

  final String? startTime;
  final String? endTime;
  final String? venueName;
  final String? addressSummary;
  final int? guestCount;

  /// Nome do homenageado do evento (aniversariante, debutante, formando…).
  ///
  /// Campo genérico: a seção continua sendo "DOS DADOS DO EVENTO". Quando
  /// nulo ou vazio nenhuma linha é impressa.
  final String? honoreeName;

  /// Forma temporal congelada do evento (v36). `null` = contínuo — o estado de
  /// toda fotografia tirada antes da v36.
  final EventDayTimesMode? dayTimesMode;

  /// Horários por dia congelados junto com o contrato (v36).
  final List<ContractEventDayTime> dayTimes;
}

class ContractPdfServiceItem {
  const ContractPdfServiceItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.unitPriceCents,
    required this.totalCents,
  });

  final String name;
  final double quantity;
  final String unit;
  final int unitPriceCents;
  final int totalCents;
}

class ContractPdfClause {
  const ContractPdfClause({
    required this.position,
    required this.title,
    required this.content,
    this.isFromLibrary = false,
  });

  final int position;
  final String title;
  final String content;
  final bool isFromLibrary;
}
