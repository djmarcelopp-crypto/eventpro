import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/quote_event_revision_service.dart';
import 'quote_clock_provider.dart';

/// Serviço de revisão pós-aprovação dos dados do evento.
///
/// O relógio vem do [quoteClockProvider] para que a revisão use o mesmo tempo
/// injetado (e testável) do resto do módulo de orçamentos.
final quoteEventRevisionServiceProvider = Provider<QuoteEventRevisionService>(
  (ref) => QuoteEventRevisionService(clock: ref.watch(quoteClockProvider)),
);
