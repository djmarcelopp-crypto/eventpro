import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/financial_receipt_service.dart';
import 'financial_clock_provider.dart';
import 'financial_entry_repository_provider.dart';
import 'financial_receipt_repository_provider.dart';

final financialReceiptServiceProvider = Provider<FinancialReceiptService>((
  ref,
) {
  return FinancialReceiptService(
    receiptRepository: ref.watch(financialReceiptRepositoryProvider),
    entryRepository: ref.watch(financialEntryRepositoryProvider),
    clock: ref.watch(financialClockProvider),
  );
});
