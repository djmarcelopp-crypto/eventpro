/// Executa um conjunto de escritas como uma unidade atômica.
///
/// Existe para que `ContractService` possa compor contrato, fotografia do
/// evento e cláusulas numa única transação sem conhecer Drift: quem sabe abrir
/// a transação é a camada de dados, injetada via provider. O domínio só declara
/// "isto precisa ser atômico".
///
/// Se [action] lançar, a implementação deve garantir que NADA foi persistido.
typedef ContractWriteTransaction =
    Future<T> Function<T>(Future<T> Function() action);

/// Execução direta, sem transação.
///
/// Usada apenas onde não há banco real do outro lado (repositórios em memória
/// nos testes) — nesse cenário não existem escritas a desfazer.
Future<T> directContractWrite<T>(Future<T> Function() action) => action();
