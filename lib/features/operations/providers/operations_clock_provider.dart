import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Injected clock for the LOTE OPERACIONAL module (test seam), following the
/// `*ClockProvider` pattern used across the project.
final operationsClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});
