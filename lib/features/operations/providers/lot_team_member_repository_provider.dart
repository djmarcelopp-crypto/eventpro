import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/drift_lot_team_member_repository.dart';
import '../data/repositories/lot_team_member_repository.dart';

final lotTeamMemberRepositoryProvider = Provider<LotTeamMemberRepository>((
  ref,
) {
  return DriftLotTeamMemberRepository(ref.watch(appDatabaseProvider));
});
