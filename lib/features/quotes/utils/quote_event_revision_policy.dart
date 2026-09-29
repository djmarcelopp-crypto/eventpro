/// Nomes canônicos dos campos do evento.
///
/// São estes os valores persistidos em `quote_revision_changes.field_name`,
/// então a lista é um contrato de dados — não renomeie sem migração.
abstract class QuoteEventFieldNames {
  static const name = 'name';
  static const type = 'type';
  static const date = 'date';

  /// Data final do evento (v34). Valor NOVO: `date` acima permanece com o
  /// significado original (data inicial) e nunca é renomeado, para não
  /// invalidar os registros de revisão já persistidos.
  static const endDate = 'endDate';

  static const startTime = 'startTime';
  static const endTime = 'endTime';
  static const venueName = 'venueName';
  static const addressSummary = 'addressSummary';
  static const guestCount = 'guestCount';
  static const honoreeName = 'honoreeName';
}

/// Política de revisão pós-aprovação dos DADOS DO EVENTO.
///
/// Exceção estreita e explícita à regra geral de que orçamento aprovado não se
/// edita: dados CADASTRAIS do evento podem ser corrigidos sem invalidar a
/// aprovação comercial, porque corrigir um nome digitado errado não altera o
/// que foi pactuado em preço, itens ou pagamento.
///
/// A política é uma allowlist. O que não está nela não é revisável — não há
/// "modo quase permitido": qualquer campo fora das duas listas é recusado.
abstract class QuoteEventRevisionPolicy {
  /// Campos cadastrais do evento que PODEM ser corrigidos após a aprovação.
  ///
  /// O homenageado é o caso motivador, mas a lista continua genérica — o
  /// conceito segue sendo "Dados do Evento", não "aniversariante".
  static const revisableFields = <String>{
    QuoteEventFieldNames.honoreeName,
    QuoteEventFieldNames.name,
    QuoteEventFieldNames.type,
    QuoteEventFieldNames.venueName,
    QuoteEventFieldNames.addressSummary,
    QuoteEventFieldNames.guestCount,
  };

  /// Campos temporais do evento, BLOQUEADOS nesta fase.
  ///
  /// Data e horário não são dado cadastral: mexem em disponibilidade de agenda,
  /// equipe, equipamentos e veículos. Ficam fora desta exceção até que exista
  /// uma regra própria para eles.
  static const blockedTemporalFields = <String>{
    QuoteEventFieldNames.date,
    QuoteEventFieldNames.endDate,
    QuoteEventFieldNames.startTime,
    QuoteEventFieldNames.endTime,
  };

  static bool canRevise(String fieldName) =>
      revisableFields.contains(fieldName);

  static bool isBlockedTemporal(String fieldName) =>
      blockedTemporalFields.contains(fieldName);

  /// Rótulo legível do campo, usado na descrição do registro de alteração.
  static String labelFor(String fieldName) {
    return switch (fieldName) {
      QuoteEventFieldNames.name => 'Nome do evento',
      QuoteEventFieldNames.type => 'Tipo do evento',
      QuoteEventFieldNames.date => 'Data do evento',
      QuoteEventFieldNames.endDate => 'Data final do evento',
      QuoteEventFieldNames.startTime => 'Horário de início',
      QuoteEventFieldNames.endTime => 'Horário de término',
      QuoteEventFieldNames.venueName => 'Local do evento',
      QuoteEventFieldNames.addressSummary => 'Endereço do evento',
      QuoteEventFieldNames.guestCount => 'Número de convidados',
      QuoteEventFieldNames.honoreeName => 'Nome do homenageado',
      _ => fieldName,
    };
  }
}
