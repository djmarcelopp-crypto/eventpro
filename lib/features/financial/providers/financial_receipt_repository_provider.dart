import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_provider.dart';
import '../data/repositories/drift_financial_receipt_repository.dart';
import '../data/repositories/financial_receipt_repository.dart';

final financialReceiptRepositoryProvider = Provider<FinancialReceiptRepository>(
  (ref) {
    final database = ref.watch(appDatabaseProvider);
    return DriftFinancialReceiptRepository(database);
  },
);
