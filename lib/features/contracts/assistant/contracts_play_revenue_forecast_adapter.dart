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

      if (page.contracts.isEmpty) {
        // A real zero, not a failure — but only when nothing was left unpriced:
        // an empty list with unpriced contracts means "cannot tell", and saying
        // "R$ 0,00" there would be an invented reassurance.
        if (page.unpricedContractCount > 0) {
          return const PlayRevenueForecastInternalFallback();
        }
        return PlayRevenueForecastEmpty(
          periodFrom: periodFrom,
          periodTo: periodTo,
        );
      }

      return PlayRevenueForecastFound(
        PlayRevenueForecastProjection(
          periodFrom: periodFrom,
          periodTo: periodTo,
          contracts: page.contracts,
          unpricedContractCount: page.unpricedContractCount,
          scanCapped: page.scanCapped,
        ),
      );
    } catch (_) {
      return const PlayRevenueForecastInternalFallback();
    }
  }
}
