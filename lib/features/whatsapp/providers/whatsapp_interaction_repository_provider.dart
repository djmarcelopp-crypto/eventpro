import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/core/database/database_provider.dart';

import '../data/repositories/drift_whatsapp_interaction_repository.dart';
import '../data/repositories/whatsapp_interaction_repository.dart';

final whatsappInteractionRepositoryProvider =
    Provider<WhatsAppInteractionRepository>((ref) {
      final database = ref.watch(appDatabaseProvider);
      return DriftWhatsAppInteractionRepository(database);
    });
