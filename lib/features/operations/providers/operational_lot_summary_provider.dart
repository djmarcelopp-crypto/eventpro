import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/operational_lot_summary.dart';
import 'operational_lots_provider.dart';

/// Status counts for the summary cards of the LOTES OPERACIONAIS screen.
///
/// Computed from the full lot pool through the domain's derived
/// [OperationalLotSummary] (never invented in the UI) and deliberately
/// ignores the active status filter so the cards show the overall operation
/// state.
final operationalLotSummaryProvider =
    Provider<AsyncValue<OperationalLotSummary>>((ref) {
      return ref.watch(operationalLotsProvider).whenData(
            OperationalLotSummary.fromLots,
          );
    });
