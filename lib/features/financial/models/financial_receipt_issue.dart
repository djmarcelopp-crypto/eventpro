/// Uma emissão concreta de um recibo (primeira via, segunda via…).
///
/// O recibo é UM documento com UM número; cada vez que ele é emitido uma
/// linha nova é registrada aqui. É esse histórico que permite responder "quando
/// a segunda via foi emitida" sem duplicar o documento nem a numeração.
class FinancialReceiptIssue {
  const FinancialReceiptIssue({
    required this.id,
    required this.receiptId,
    required this.copyNumber,
    required this.issuedAt,
    required this.issuedDate,
  });

  final String id;
  final String receiptId;

  /// 1 = primeira via; 2 = segunda via; 3 = terceira via…
  final int copyNumber;

  final DateTime issuedAt;
  final DateTime issuedDate;

  bool get isFirstCopy => copyNumber == 1;
  bool get isSecondCopy => copyNumber > 1;

  /// Rótulo exibido no documento e no histórico (`1ª via`, `2ª via`…).
  String get label => '$copyNumberª via';

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FinancialReceiptIssue &&
            other.id == id &&
            other.receiptId == receiptId &&
            other.copyNumber == copyNumber &&
            other.issuedAt == issuedAt &&
            other.issuedDate == issuedDate;
  }

  @override
  int get hashCode => Object.hash(id, receiptId, copyNumber, issuedAt, issuedDate);
}
