import 'package:eventpro/features/whatsapp/data/repositories/whatsapp_interaction_repository.dart';
import 'package:eventpro/features/whatsapp/models/whatsapp_interaction.dart';

/// D1 — fake em memória do registro local de interações WhatsApp.
class FakeWhatsAppInteractionRepository
    implements WhatsAppInteractionRepository {
  final List<WhatsAppInteraction> _rows = [];
  final Set<String> _wamids = {};
  int upsertCount = 0;

  List<WhatsAppInteraction> get all => List.unmodifiable(_rows);

  @override
  Future<void> upsert(WhatsAppInteraction interaction) async {
    upsertCount++;
    final index = _rows.indexWhere((row) => row.id == interaction.id);
    if (index >= 0) {
      _rows[index] = interaction;
    } else {
      _rows.add(interaction);
    }
    _wamids.add(interaction.wamid);
  }

  @override
  Future<List<WhatsAppInteraction>> listAll() async => all;

  @override
  Future<WhatsAppInteraction?> findByWamid(String wamid) async {
    for (final row in _rows) {
      if (row.wamid == wamid) return row;
    }
    return null;
  }

  @override
  Future<WhatsAppInteraction?> findById(String id) async {
    for (final row in _rows) {
      if (row.id == id) return row;
    }
    return null;
  }

  @override
  Future<bool> existsWamid(String wamid) async => _wamids.contains(wamid);
}
