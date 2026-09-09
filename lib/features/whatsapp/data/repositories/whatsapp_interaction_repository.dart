import '../../models/whatsapp_interaction.dart';

/// D1 — registro local (SQLite) das interações WhatsApp processadas.
///
/// Toda interação recebida/enviada fica persistida localmente para histórico,
/// contexto, auditoria e evolução para a memória operacional do DJ PRO AI.
abstract class WhatsAppInteractionRepository {
  /// Insere ou atualiza (por id) uma interação local.
  Future<void> upsert(WhatsAppInteraction interaction);

  Future<List<WhatsAppInteraction>> listAll();

  Future<WhatsAppInteraction?> findByWamid(String wamid);

  Future<bool> existsWamid(String wamid);
}
