import 'package:drift/drift.dart';
import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/core/database/converters/timestamp_converter.dart';
import 'package:eventpro/features/agenda/models/agenda_block.dart';
import 'package:eventpro/features/agenda/models/agenda_occupancy.dart';

abstract class AgendaBlockMapper {
  static AgendaBlock toDomain(AgendaBlockRow row) {
    return AgendaBlock(
      id: row.id,
      title: row.title,
      notes: row.notes,
      start: TimestampConverter.fromUtcMillis(row.start),
      end: TimestampConverter.fromUtcMillis(row.end),
      createdAt: TimestampConverter.fromUtcMillis(row.createdAt),
      updatedAt: TimestampConverter.fromUtcMillis(row.updatedAt),
      scope: _scopeFromName(row.scope),
      kind: _kindFromName(row.kind),
    );
  }

  static AgendaBlocksCompanion toInsertCompanion(AgendaBlock block) {
    return _toCompanion(block);
  }

  static AgendaBlocksCompanion toUpdateCompanion(AgendaBlock block) {
    return _toCompanion(block);
  }

  /// `null` (coluna ausente em registros legados) é tratado como [commercial].
  static AgendaOccupancyScope _scopeFromName(String? name) {
    if (name == null || name.isEmpty) {
      return AgendaOccupancyScope.commercial;
    }
    return AgendaOccupancyScope.values.firstWhere(
      (value) => value.name == name,
      orElse: () => AgendaOccupancyScope.commercial,
    );
  }

  /// `null`/vazio (registros anteriores à v37) ou valor desconhecido é tratado
  /// como [AgendaBlockKind.block]: nunca promove um registro a evento por
  /// acidente de leitura.
  static AgendaBlockKind _kindFromName(String? name) {
    if (name == null || name.isEmpty) {
      return AgendaBlockKind.block;
    }
    return AgendaBlockKind.values.firstWhere(
      (value) => value.name == name,
      orElse: () => AgendaBlockKind.block,
    );
  }

  static AgendaBlocksCompanion _toCompanion(AgendaBlock block) {
    return AgendaBlocksCompanion.insert(
      id: block.id,
      title: block.title,
      notes: Value(block.notes),
      start: TimestampConverter.toUtcMillis(block.start),
      end: TimestampConverter.toUtcMillis(block.end),
      createdAt: TimestampConverter.toUtcMillis(block.createdAt),
      updatedAt: TimestampConverter.toUtcMillis(block.updatedAt),
      scope: Value(block.scope.name),
      kind: Value(block.kind.name),
    );
  }
}
