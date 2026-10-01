import '../../services/assistant_capabilities.dart';
import 'play_revenue_forecast_result.dart';

/// Read-only revenue forecast behind the DJ PRO AI conversation.
///
/// **CP-6 (Product Owner decision):** the forecast is the sum of the values of
/// the **signed contracts** whose event falls inside the consulted period.
/// Approved quotes and issued invoices are deliberately **not** part of it, and
/// the Financial module stays out of the assistant's read scope in this cycle.
///
/// Implemented in the contracts module; the assistant domain only depends on
/// this contract, never on ERP repositories.
abstract class PlayRevenueForecastPort {
  Future<PlayRevenueForecastResult> forecastSignedContracts({
    required DateTime periodFrom,
    required DateTime periodTo,
    required AssistantCapabilities capabilities,
  });
}
