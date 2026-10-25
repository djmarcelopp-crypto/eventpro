import 'package:eventpro/core/database/app_database.dart';

import '../../models/whatsapp_interaction.dart';
import '../mappers/whatsapp_interaction_mapper.dart';
import 'whatsapp_interaction_repository.dart';

/// D1 — implementação Drift do registro local de interações WhatsApp.
class DriftWhatsAppInteractionRepository
    implements WhatsAppInteractionRepository {
  DriftWhatsAppInteractionRepository(
    this._database, {
    this._mapper = const WhatsAppInteractionMapper(),
  });

  final AppDatabase _database;
  final WhatsAppInteractionMapper _mapper;

  @override
  Future<void> upsert(WhatsAppInteraction interaction) {
    return _database.whatsAppInteractionsDao.updateRow(
      _mapper.toCompanion(interaction),
    );
  }

  @override
  Future<List<WhatsAppInteraction>> listAll() async {
    final rows = await _database.whatsAppInteractionsDao.getAllOrdered();
    return rows.map(_mapper.toDomain).toList(growable: false);
  }

  @override
  Future<WhatsAppInteraction?> findByWamid(String wamid) async {
    final row = await _database.whatsAppInteractionsDao.findByWamid(wamid);
    return row == null ? null : _mapper.toDomain(row);
  }

  @override
  Future<WhatsAppInteraction?> findById(String id) async {
    final row = await _database.whatsAppInteractionsDao.findById(id);
    return row == null ? null : _mapper.toDomain(row);
  }

  @override
  Future<bool> existsWamid(String wamid) {
    return _database.whatsAppInteractionsDao.existsWamid(wamid);
  }
}
