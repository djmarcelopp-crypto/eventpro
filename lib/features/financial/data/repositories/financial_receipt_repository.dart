import 'package:eventpro/features/financial/models/financial_receipt.dart';
import 'package:eventpro/features/financial/models/financial_receipt_issue.dart';

/// Contrato de persistência dos recibos do Financeiro.
///
/// O serviço de domínio ([FinancialReceiptService]) é o único responsável
/// pelas regras; o repositório apenas grava e lê. As duas escritas que
/// precisam ser atômicas (documento + primeira via, documento + nova via) são
/// expostas como operações únicas de propósito.
abstract class FinancialReceiptRepository {
  Future<List<FinancialReceipt>> listAll();

  Future<FinancialReceipt?> findById(String id);

  Future<List<FinancialReceipt>> listByEntryId(String entryId);

  /// Recibos de vários lançamentos de uma vez (usado pela tabela do Financeiro
  /// para sinalizar rapidamente quais linhas já têm recibo).
  Future<List<FinancialReceipt>> listByEntryIds(Iterable<String> entryIds);

  /// Histórico de emissões (1ª via, 2ª via…) de um recibo, em ordem.
  Future<List<FinancialReceiptIssue>> listIssues(String receiptId);

  /// Reserva o próximo número anual. Monotônico: um número reservado nunca é
  /// reutilizado, mesmo após cancelamento.
  Future<int> reserveNextNumber(int year);

  /// Grava o documento e a primeira via atomicamente.
  Future<void> insertWithFirstIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  });

  /// Atualiza o documento (contador de vias / cancelamento) e registra a nova
  /// emissão atomicamente.
  Future<void> updateWithIssue({
    required FinancialReceipt receipt,
    required FinancialReceiptIssue issue,
  });

  /// Atualiza somente o documento (cancelamento sem nova emissão).
  Future<void> update(FinancialReceipt receipt);
}
