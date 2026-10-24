import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/financial_activity_item.dart';
import '../utils/financial_activity_builder.dart';
import 'financial_entries_provider.dart';

/// Recent financial activity, derived exclusively from the real entry set.
///
/// Reads the unfiltered list on purpose: the feed is a timeline of what
/// happened, not a projection of the current filter. It stays populated while
/// the user narrows the table.
final financialActivityProvider =
    Provider<AsyncValue<List<FinancialActivityItem>>>((ref) {
      final entriesAsync = ref.watch(financialEntriesProvider);
      return entriesAsync.whenData(
        (entries) => FinancialActivityBuilder.build(entries),
      );
    });
