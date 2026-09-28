import 'package:eventpro/core/database/database_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/contract_write_transaction.dart';

/// Transação real da criação de contrato, apoiada no banco da aplicação.
///
/// Fica isolada em provider próprio justamente para que os testes que usam
/// repositórios em memória possam substituí-la sem tocar no banco real — o
/// `contractServiceProvider` depende desta, e não de `appDatabaseProvider`.
final contractWriteTransactionProvider = Provider<ContractWriteTransaction>((
  ref,
) {
  final database = ref.watch(appDatabaseProvider);
  return <T>(Future<T> Function() action) => database.transaction(action);
});
