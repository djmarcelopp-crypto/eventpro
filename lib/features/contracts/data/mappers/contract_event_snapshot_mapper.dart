import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/civil_date_converter.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';

/// Conversão entre o domínio [ContractEventSnapshot] e a tabela
/// `contract_event_snapshots`.
///
/// O domínio usa `date` (mesmo vocabulário de `QuoteEventSnapshot` e do PDF do
/// contrato); a coluna persistida é `event_date`, em ISO, seguindo a convenção
/// já usada por `quote_event_snapshots`.
abstract class ContractEventSnapshotMapper {
  static ContractEventSnapshot toDomain(ContractEventSnapshotRow row) {
    return ContractEventSnapshot(
      contractId: row.contractId,
      name: row.name,
      type: row.type,
      date: CivilDateConverter.fromIsoDate(row.eventDate),
      endDate: CivilDateConverter.fromIsoDate(row.eventEndDate),
      startTime: row.startTime,
      endTime: row.endTime,
      venueName: row.venueName,
      addressSummary: row.addressSummary,
      guestCount: row.guestCount,
      honoreeName: row.honoreeName,
      frozenAt: TimestampConverter.fromUtcMillis(row.frozenAt),
    );
  }

  static ContractEventSnapshotsCompanion toInsertCompanion(
    ContractEventSnapshot snapshot,
  ) {
    return ContractEventSnapshotsCompanion.insert(
      contractId: snapshot.contractId,
      frozenAt: TimestampConverter.toUtcMillis(snapshot.frozenAt),
      name: Value(snapshot.name),
      type: Value(snapshot.type),
      eventDate: Value(CivilDateConverter.toIsoDate(snapshot.date)),
      eventEndDate: Value(CivilDateConverter.toIsoDate(snapshot.endDate)),
      startTime: Value(snapshot.startTime),
      endTime: Value(snapshot.endTime),
      venueName: Value(snapshot.venueName),
      addressSummary: Value(snapshot.addressSummary),
      guestCount: Value(snapshot.guestCount),
      honoreeName: Value(snapshot.honoreeName),
    );
  }
}
