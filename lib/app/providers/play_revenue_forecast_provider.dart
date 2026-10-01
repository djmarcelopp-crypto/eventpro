import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:eventpro/features/assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import 'package:eventpro/features/contracts/assistant/contracts_play_revenue_forecast_adapter.dart';
import 'package:eventpro/features/contracts/providers/contract_event_snapshot_repository_provider.dart';
import 'package:eventpro/features/contracts/providers/contract_repository_provider.dart';
import 'package:eventpro/features/contracts/utils/contract_query_service.dart';
import 'package:eventpro/features/contracts/utils/contract_revenue_forecast_service.dart';
import 'package:eventpro/features/quotes/providers/quote_repository_provider.dart';

/// App composition root for the PLAY "faturamento previsto" read.
///
/// **CP-6 product decision:** the forecast is the sum of the values of the
/// **signed contracts** whose event falls inside the consulted period. Approved
/// quotes and issued invoices are excluded, and the Financial module is not read
/// anywhere in this path.
///
/// READ-ONLY: the port only sums reads. No contract, quote or invoice write port
/// is provided, so no PLAY surface can mutate anything through a forecast — and
/// `financialEntry`/`invoice` stay out of the assistant's read scope this cycle.
final playRevenueForecastPortProvider = Provider<PlayRevenueForecastPort>((ref) {
  final service = ContractRevenueForecastService(
    contractQueryService: ContractQueryService(
      ref.watch(contractRepositoryProvider),
    ),
    snapshotRepository: ref.watch(contractEventSnapshotRepositoryProvider),
    quoteRepository: ref.watch(quoteRepositoryProvider),
  );
  return ContractsPlayRevenueForecastAdapter(service);
});
