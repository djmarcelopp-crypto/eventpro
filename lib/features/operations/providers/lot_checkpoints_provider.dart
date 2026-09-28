import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/lot_checkpoint.dart';
import '../models/lot_checkpoint_operation_result.dart';
import '../models/lot_checkpoint_status.dart';
import '../models/lot_checkpoint_type.dart';
import '../utils/lot_checkpoint_service.dart';
import 'lot_checkpoint_repository_provider.dart';
import 'lot_checkpoint_service_provider.dart';

class LotCheckpointsNotifier extends AsyncNotifier<List<LotCheckpoint>> {
  LotCheckpointsNotifier(this.lotId);

  final String lotId;

  @override
  Future<List<LotCheckpoint>> build() async {
    return ref.read(lotCheckpointRepositoryProvider).listByLotId(lotId);
  }

  LotCheckpointService get _service => ref.read(lotCheckpointServiceProvider);

  /// Registers a checkpoint of the logistics cycle.
  Future<LotCheckpointOperationResult> register({
    required LotCheckpointType type,
    LotCheckpointStatus status = LotCheckpointStatus.completed,
    DateTime? occurredAt,
    String? responsibleTeamMemberId,
    String? observation,
    int? quantityChecked,
  }) async {
    final result = await _service.register(
      lotId: lotId,
      type: type,
      status: status,
      occurredAt: occurredAt,
      responsibleTeamMemberId: responsibleTeamMemberId,
      observation: observation,
      quantityChecked: quantityChecked,
    );
    if (result.isSuccess && result.checkpoint != null) {
      final current = state.value ?? const <LotCheckpoint>[];
      final next = [...current, result.checkpoint!]
        ..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
      state = AsyncValue.data(List<LotCheckpoint>.unmodifiable(next));
    }
    return result;
  }
}

final lotCheckpointsProvider =
    AsyncNotifierProvider.family<
      LotCheckpointsNotifier,
      List<LotCheckpoint>,
      String
    >(LotCheckpointsNotifier.new);
