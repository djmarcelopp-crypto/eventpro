import 'package:eventpro/core/database/app_database.dart';
import 'package:eventpro/features/contracts/data/mappers/contract_clause_library_mapper.dart';
import 'package:eventpro/features/contracts/models/contract_clause_applicability.dart';
import 'package:eventpro/features/contracts/models/contract_clause_library_item.dart';

/// Item declarativo do seed da biblioteca de cláusulas.
class ContractClauseLibrarySeedItem {
  const ContractClauseLibrarySeedItem({
    required this.id,
    required this.position,
    required this.title,
    required this.summary,
    required this.content,
    this.applicability = ContractClauseApplicability.todos,
  });

  final String id;
  final int position;
  final String title;
  final String summary;
  final String content;
  final ContractClauseApplicability applicability;
}

/// Biblioteca inicial de cláusulas padrão para contratos de prestação de
/// serviços de eventos (DJ, sonorização, iluminação, estrutura, produção,
/// operação técnica e locação de equipamentos).
///
/// As cláusulas são MODELOS de contrato: textos genéricos e parametrizados
/// (ex.: {{cliente}}, {{evento}}, {{valor_total}}) que devem ser revisados e
/// personalizados pela empresa. Não configuram garantia de validade jurídica
/// universal.
///
/// [seedIfEmpty] insere os 16 modelos somente quando a biblioteca está vazia
/// (banco limpo) — o sistema funciona mesmo após um banco novo.
abstract class ContractClauseLibrarySeed {
  static const items = <ContractClauseLibrarySeedItem>[
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-01',
      position: 1,
      title: 'OBJETO DO CONTRATO',
      summary:
          'Objeto da prestação de serviços e vínculo com o orçamento de origem.',
      content:
          'O presente instrumento tem por objeto a prestação de serviços de '
          'produção, sonorização, iluminação e operação técnica para o evento '
          '"{{evento}}", a ser realizado em {{data_evento}}, no local '
          '{{local_evento}}, conforme as especificações, quantitativos e valores '
          'descritos no Orçamento {{numero_orcamento}}, que passa a integrar este '
          'contrato independentemente de transcrição, para todos os fins de direito.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-02',
      position: 2,
      title: 'SERVIÇOS CONTRATADOS',
      summary: 'Equipamentos, equipe e escopo dos serviços contratados.',
      content:
          'A CONTRATADA prestará os serviços contratados em favor de '
          '{{cliente}} de acordo com a proposta comercial apresentada e aprovada, '
          'contemplando a disponibilização de equipamentos, equipe técnica '
          'qualificada e demais itens descritos no orçamento de referência. '
          'Eventuais serviços adicionais dependerão de prévia autorização escrita '
          'do CONTRATANTE e de ajuste de valores.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-03',
      position: 3,
      title: 'VALOR E CONDIÇÕES DE PAGAMENTO',
      summary: 'Valor total e condições de pagamento pactuadas no orçamento.',
      content:
          'Pela prestação dos serviços, o CONTRATANTE pagará à CONTRATADA o '
          'valor total de {{valor_total}}, nas condições e prazos descritos no '
          'Orçamento {{numero_orcamento}}, especialmente quanto à '
          '{{forma_pagamento}}. O não pagamento nas datas pactuadas sujeita o '
          'CONTRATANTE aos encargos previstos na cláusula de atrasos e '
          'inadimplência.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-04',
      position: 4,
      title: 'PRAZO E VALIDADE',
      summary: 'Vigência do contrato e validade vinculada ao orçamento.',
      content:
          'O presente contrato é celebrado por prazo determinado, '
          'iniciando-se na data de sua assinatura e encerrando-se com o '
          'cumprimento integral das obrigações dele decorrentes, incluída a '
          'realização do evento {{evento}} e o recebimento dos valores pactuados. '
          'A validade do contrato está condicionada à vigência e regularidade do '
          'orçamento de origem.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-05',
      position: 5,
      title: 'MONTAGEM, DESMONTAGEM E OPERAÇÃO',
      summary: 'Montagem, operação e desmontagem dos equipamentos.',
      content:
          'A CONTRATADA realizará a montagem, operação e desmontagem dos '
          'equipamentos nos horários previamente acordados com o CONTRATANTE e/ou '
          'o responsável pelo local, observando as normas de segurança aplicáveis. '
          'A desmontagem será realizada ao final do evento ou conforme cronograma '
          'definido, e a retirada dos equipamentos do local ocorrerá dentro do '
          'prazo pactuado entre as partes.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-06',
      position: 6,
      title: 'RESPONSABILIDADES DA CONTRATADA',
      summary: 'Garantias e responsabilidades da empresa contratada.',
      content:
          'A CONTRATADA ({{contratada}}) será responsável pela qualidade '
          'técnica dos serviços, pelo bom funcionamento dos equipamentos durante '
          'o evento e pela conduta profissional de sua equipe. A CONTRATADA '
          'responderá pelos danos comprovadamente causados a terceiros por culpa '
          'de seus prepostos, no exercício das atividades contratadas.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-07',
      position: 7,
      title: 'RESPONSABILIDADES DO CONTRATANTE',
      summary: 'Obrigações e responsabilidades do contratante.',
      content:
          'O CONTRATANTE será responsável pela obtenção das autorizações, '
          'licenças e alvarás necessários à realização do evento, bem como pela '
          'disponibilização do local, infraestrutura, energia elétrica e condições '
          'de acesso no prazo necessário à montagem. Cabe ainda ao CONTRATANTE '
          'garantir a segurança dos participantes e a observância das regras do '
          'local do evento.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-08',
      position: 8,
      title: 'ALTERAÇÕES NO EVENTO',
      summary: 'Regras para alteração de data, local ou escopo.',
      content:
          'Qualquer alteração no evento — incluindo data, local, horário ou '
          'escopo dos serviços — deverá ser comunicada por escrito à CONTRATADA '
          'com antecedência mínima compatível com o replanejamento, podendo '
          'resultar em readequação de valores e prazos, mediante novo orçamento '
          'ou aditivo ao presente contrato.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-09',
      position: 9,
      title: 'CANCELAMENTO E RESCISÃO',
      summary: 'Cancelamento e rescisão por qualquer das partes.',
      content:
          'Em caso de cancelamento do evento por qualquer das partes, '
          'aplicar-se-ão as condições pactuadas no Orçamento {{numero_orcamento}}. '
          'A parte que der causa à rescisão antecipada responderá pelas perdas e '
          'danos comprovadamente sofridos, observados os valores de sinal e multa '
          'eventualmente previstos.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-10',
      position: 10,
      title: 'ATRASOS OU INADIMPLÊNCIA',
      summary: 'Multa, juros e consequências do atraso no pagamento.',
      content:
          'O atraso no pagamento de qualquer parcela implicará a incidência '
          'de multa de 2% (dois por cento) e juros de mora de 1% (um por cento) ao '
          'mês, calculados pro rata die, além de correção monetária. Em caso de '
          'inadimplência superior a 15 (quinze) dias, a CONTRATADA poderá '
          'suspender a prestação dos serviços ou rescindir o contrato, sem '
          'prejuízo das demais penalidades cabíveis.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-11',
      position: 11,
      title: 'DANOS A EQUIPAMENTOS',
      summary: 'Responsabilidade por danos aos equipamentos.',
      content:
          'Os equipamentos permanecem sob a responsabilidade da CONTRATADA '
          'durante todo o período do evento. O CONTRATANTE será responsável pelos '
          'danos causados aos equipamentos por terceiros, por atos de seus '
          'convidados, por condições inadequadas do local ou por descumprimento '
          'das orientações técnicas repassadas.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-12',
      position: 12,
      title: 'INFRAESTRUTURA E ACESSO AO LOCAL',
      summary: 'Acesso, energia e infraestrutura do local do evento.',
      content:
          'O CONTRATANTE deverá assegurar acesso livre ao local do evento '
          'para montagem, operação e desmontagem, inclusive para veículos e equipe '
          'da CONTRATADA, disponibilizando pontos de energia elétrica compatíveis '
          'com a carga dos equipamentos, em quantidade e localização previamente '
          'acordadas.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-13',
      position: 13,
      title: 'FORÇA MAIOR',
      summary: 'Caso fortuito e força maior.',
      content:
          'Nenhuma das partes será responsabilizada pelo inadimplemento das '
          'obrigações decorrente de caso fortuito ou força maior, assim entendidos '
          'os eventos imprevisíveis e inevitáveis, devendo a parte afetada '
          'comunicar a outra imediatamente e envidar os melhores esforços para '
          'mitigar os impactos.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-14',
      position: 14,
      title: 'USO DE IMAGEM',
      summary: 'Registro e divulgação de imagens do evento.',
      content:
          'A CONTRATADA poderá registrar imagens do evento para fins de '
          'portfólio e divulgação em seus canais, salvo manifestação contrária do '
          'CONTRATANTE manifestada por escrito antes da realização do evento. O '
          'uso comercial das imagens por terceiros dependerá de autorização '
          'expressa das partes.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-15',
      position: 15,
      title: 'DISPOSIÇÕES GERAIS',
      summary: 'Aditivos, alterações e validade do instrumento.',
      content:
          'Este contrato somente poderá ser alterado por aditivo escrito e '
          'assinado por ambas as partes. As partes reconhecem que o Contrato '
          '{{numero_contrato}} e o Orçamento {{numero_orcamento}} contêm todas as '
          'informações necessárias à execução do presente instrumento. O presente '
          'contrato é firmado em caráter de irrevogabilidade e irretratabilidade.',
    ),
    ContractClauseLibrarySeedItem(
      id: 'seed-clause-16',
      position: 16,
      title: 'FORO',
      summary: 'Foro competente para dirimir controvérsias.',
      content:
          'Fica eleito o foro da comarca da sede da CONTRATADA para dirimir '
          'as dúvidas ou controvérsias oriundas do presente contrato, com renúncia '
          'expressa a qualquer outro, por mais privilegiado que seja.',
    ),
  ];

  /// Insere as 16 cláusulas iniciais somente quando a biblioteca está vazia.
  ///
  /// Idempotente: se já existir qualquer cláusula cadastrada, nada é alterado.
  static Future<void> seedIfEmpty(
    AppDatabase database, {
    DateTime Function()? clock,
  }) async {
    final existing = await database.contractClauseLibraryDao.getAllOrdered();
    if (existing.isNotEmpty) return;

    final now = (clock ?? DateTime.now)();
    for (final seed in items) {
      await database.contractClauseLibraryDao.insertRow(
        ContractClauseLibraryMapper.toInsertCompanion(
          ContractClauseLibraryItem(
            id: seed.id,
            title: seed.title,
            summary: seed.summary,
            content: seed.content,
            applicability: seed.applicability,
            active: true,
            position: seed.position,
            createdAt: now,
            updatedAt: now,
          ),
        ),
      );
    }
  }
}
