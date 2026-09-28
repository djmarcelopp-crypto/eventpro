import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_status_history_entry.dart';
import 'lot_status_history_repository_provider.dart';

/// Status history (audit trail) of an operational lot, ordered by change time.
final lotStatusHistoryProvider =
    FutureProvider.family<List<LotStatusHistoryEntry>, String>((ref, lotId) {
      return ref.read(lotStatusHistoryRepositoryProvider).listByLotId(lotId);
    });
