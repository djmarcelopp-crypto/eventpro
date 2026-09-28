import 'quote_status.dart';

/// Em que regime a tela `/quotes/:id/edit` está operando.
///
/// A tela é uma só — de propósito. Um orçamento aprovado não ganha uma tela
/// paralela: ele entra no MESMO formulário, com os campos comerciais travados.
/// Isso evita duas telas divergindo com o tempo e deixa explícito, num único
/// lugar, o que cada estado permite.
enum QuoteEditMode {
  /// Orçamento novo (`/quotes/new`).
  creation,

  /// Rascunho: edição completa, inclusive dados comerciais.
  draftEdit,

  /// Aprovado: revisão dos DADOS DO EVENTO apenas.
  eventRevision,

  /// Estado que não permite edição nenhuma (enviado, recusado, cancelado).
  locked;

  /// `true` quando a tela abre o formulário para edição.
  bool get isEditable => this != QuoteEditMode.locked;

  /// `true` quando os dados comerciais estão travados.
  bool get isRevision => this == QuoteEditMode.eventRevision;

  /// `true` quando a tela está criando um orçamento (sem edição de existente).
  bool get isCreation => this == QuoteEditMode.creation;
}

/// Traduz o status do orçamento no regime de edição correspondente.
///
/// Regra única e determinística: qualquer estado que não seja `draft` ou
/// `approved` é [QuoteEditMode.locked]. Não há caminho para "quase editável".
abstract class QuoteEditModeResolver {
  static QuoteEditMode resolve(QuoteStatus status) {
    return switch (status) {
      QuoteStatus.draft => QuoteEditMode.draftEdit,
      QuoteStatus.approved => QuoteEditMode.eventRevision,
      QuoteStatus.sent ||
      QuoteStatus.rejected ||
      QuoteStatus.cancelled => QuoteEditMode.locked,
    };
  }
}
