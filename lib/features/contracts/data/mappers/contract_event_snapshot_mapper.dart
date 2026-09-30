import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/civil_date_converter.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/contracts/models/contract_event_day_time.dart';
import 'package:eventpro/features/contracts/models/contract_event_snapshot.dart';
import 'package:eventpro/features/quotes/models/event_day_times_mode.dart';

/// Conversão entre o domínio [ContractEventSnapshot] e a tabela
/// `contract_event_snapshots`.
///
/// O domínio usa `date` (mesmo vocabulário de `QuoteEventSnapshot` e do PDF do
/// contrato); a coluna persistida é `event_date`, em ISO, seguindo a convenção
/// já usada por `quote_event_snapshots`.
abstract class ContractEventSnapshotMapper {
  static ContractEventSnapshot toDomain(
    ContractEventSnapshotRow row, {
    List<ContractEventDayTimeRow> dayTimeRows = const [],
  }) {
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
      dayTimesMode: EventDayTimesMode.fromStorageName(row.dayTimesMode),
      dayTimes: _dayTimesToDomain(dayTimeRows),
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
      dayTimesMode: Value(
        EventDayTimesMode.toStorageName(snapshot.dayTimesMode),
      ),
    );
  }

  /// Horários por dia congelados -> linhas da tabela filha. Lista vazia é o
  /// caso normal (evento contínuo, ou por dia herdando o par global), e não
  /// gera nenhuma linha sintética.
  static List<ContractEventDayTimesCompanion> toDayTimeCompanions(
    ContractEventSnapshot snapshot,
  ) {
    return [
      for (final dayTime in snapshot.dayTimes)
        ContractEventDayTimesCompanion.insert(
          contractId: snapshot.contractId,
          dayDate: CivilDateConverter.toIsoDate(dayTime.date)!,
          startTime: Value(dayTime.startTime),
          endTime: Value(dayTime.endTime),
        ),
    ];
  }

  /// Linhas filhas -> domínio. Um `day_date` corrompido é DESCARTADO em vez de
  /// derrubar a leitura da fotografia: a fotografia é imutável e precisa
  /// continuar legível mesmo diante de um registro inconsistente.
  static List<ContractEventDayTime> _dayTimesToDomain(
    List<ContractEventDayTimeRow> rows,
  ) {
    final result = <ContractEventDayTime>[];
    for (final row in rows) {
      final date = CivilDateConverter.fromIsoDate(row.dayDate);
      if (date == null) {
        continue;
      }
      result.add(
        ContractEventDayTime(
          date: date,
          startTime: row.startTime,
          endTime: row.endTime,
        ),
      );
    }
    return List.unmodifiable(result);
  }
}
