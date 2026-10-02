import '../../assistant/domain/play_revenue_forecast/play_revenue_forecast.dart';
import '../../assistant/services/assistant_capabilities.dart';
import '../utils/contract_revenue_forecast_service.dart';

/// Contracts-module implementation of [PlayRevenueForecastPort].
///
/// Mirrors `ContractsPlayContractSummaryAdapter`: the assistant domain depends
/// only on the port, and the ERP join lives here, in the module that owns the
/// data.
///
/// READ-ONLY. There is no write capability to check for a forecast, and no
/// mutation path consumes this adapter. The Financial module is deliberately not
/// read — per the CP-6 product decision the forecast is built from signed
/// contracts only.
class ContractsPlayRevenueForecastAdapter implements PlayRevenueForecastPort {
  const ContractsPlayRevenueForecastAdapter(this._service);

  final ContractRevenueForecastService _service;

  @override
  Future<PlayRevenueForecastResult> forecastSignedContracts({
    required DateTime periodFrom,
    required DateTime periodTo,
    required AssistantCapabilities capabilities,
  }) async {
    try {
      // Read-only gate. No contract write capability exists to reach for.
      if (!capabilities.canExecuteStructuredContractRead) {
        return const PlayRevenueForecastCapabilityDisabled();
      }

      final page = await _service.forecast(from: periodFrom, to: periodTo);
      if (page.invalidPeriod) {
        return const PlayRevenueForecastInvalidPeriod();
      }

      if (page.contracts.isNotEmpty) {
        return PlayRevenueForecastFound(
          PlayRevenueForecastProjection(
            periodFrom: periodFrom,
            periodTo: periodTo,
            contracts: page.contracts,
            unpricedInPeriodCount: page.unpricedInPeriodCount,
            undatedContractCount: page.undatedContractCount,
            scanCapped: page.scanCapped,
          ),
        );
      }

      // Nothing was summed. A real zero can only be claimed when nothing was
      // left unresolved: an undated signed contract might belong to this period,
      // and a contract inside it with no resolvable value certainly does. In
      // both cases "R$ 0,00" would be an invented reassurance — and the read did
      // not fail, so it is not a retryable error either.
      if (page.unpricedInPeriodCount > 0 || page.undatedContractCount > 0) {
        return PlayRevenueForecastIncomplete(
          periodFrom: periodFrom,
          periodTo: periodTo,
          unpricedInPeriodCount: page.unpricedInPeriodCount,
          undatedContractCount: page.undatedContractCount,
        );
      }

      return PlayRevenueForecastEmpty(
        periodFrom: periodFrom,
        periodTo: periodTo,
      );
    } catch (_) {
      // Only a real read failure lands here. Retrying may help.
      return const PlayRevenueForecastInternalFallback();
    }
  }
}
