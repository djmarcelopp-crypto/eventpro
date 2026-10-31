import '../../services/assistant_capabilities.dart';
import '../play_module_query/play_module.dart';
import 'play_tool_definition.dart';

/// The DJ PRO AI's real capability catalogue.
///
/// CP-1 — this is the source of truth for *what the assistant can do right
/// now*. It is deliberately separate from the AI-028 mock registry
/// (`LocalAssistantToolRegistry`), which exists for the tool-framework
/// contracts only and has no ERP effect.
///
/// Two rules keep it honest:
///
/// 1. A tool is listed here only when a real path behind it exists today. A
///    module that is not wired yet is described in [pendingTopics], which is
///    used for phrasing only and never for execution.
/// 2. Everything is data. The catalogue cannot query, cannot write and cannot
///    invent a result — it only tells the conversation and the (future)
///    tool-calling loop what is available.
class PlayToolRegistry {
  const PlayToolRegistry();

  /// Tools with a real implementation behind them today.
  static const List<PlayToolDefinition> tools = [
    PlayToolDefinition(
      id: 'agenda.queryAgenda',
      wireName: 'query_agenda',
      module: PlayModule.agenda,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredAgendaRead,
      abilityPhrase: 'consultar sua agenda',
      keywords: [
        'agenda',
        'compromisso',
        'compromissos',
        'evento de hoje',
        'eventos',
        'meu dia',
        'o que tenho',
        'tenho hoje',
        'tenho amanha',
        'tenho amanhã',
        'livre',
        'ocupado',
        'agendado',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
          'titleContains': {'type': 'string'},
        },
      },
      description: 'Eventos da agenda por dia, período ou título.',
    ),
    PlayToolDefinition(
      id: 'agenda.checkAvailability',
      wireName: 'check_availability',
      module: PlayModule.agenda,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredAgendaRead,
      abilityPhrase: 'verificar se um horário está livre',
      keywords: [
        'esta livre',
        'está livre',
        'ta livre',
        'tá livre',
        'disponivel na agenda',
        'disponível na agenda',
        'posso marcar',
        'tenho horario',
        'tenho horário',
        'conflito',
        'choque de horario',
        'choque de horário',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'date': {'type': 'string', 'format': 'date'},
          'periodStart': {'type': 'string', 'format': 'date-time'},
          'periodEnd': {'type': 'string', 'format': 'date-time'},
        },
        'required': ['date'],
      },
      description: 'Livre/ocupado para um dia ou uma janela explícita.',
    ),
    // CLIMA — a única ferramenta de informação EXTERNA do catálogo. Lê a
    // previsão real do local já configurado na Agenda (Open-Meteo, sem chave).
    // Existe porque "vai chover amanhã?" é uma pergunta que o dono de uma
    // empresa de eventos faz o tempo todo, e sem esta ferramenta o assistente
    // só podia dizer que não sabia.
    PlayToolDefinition(
      id: 'agenda.weather',
      wireName: 'consult_weather',
      module: PlayModule.agenda,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredAgendaRead,
      abilityPhrase: 'ver a previsão do tempo',
      keywords: [
        'clima',
        'tempo',
        'previsao',
        'previsão',
        'previsao do tempo',
        'previsão do tempo',
        'chuva',
        'chover',
        'chove',
        'vai chover',
        'temperatura',
        'frio',
        'calor',
        'umidade',
        'vento',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'day': {
            'type': 'string',
            'description':
                'Dia da previsão: "hoje", "amanhã", "depois de amanhã", um '
                'dia da semana ("sábado") ou uma data ISO (AAAA-MM-DD).',
          },
          'period': {
            'type': 'string',
            'enum': ['manhã', 'tarde', 'noite', 'dia'],
            'description': 'Recorte do dia que o usuário quer saber.',
          },
        },
      },
      description:
          'Previsão do tempo real por dia e por período, para o local '
          'configurado na Agenda.',
    ),
    PlayToolDefinition(
      id: 'agenda.createEvent',
      wireName: 'create_event',
      module: PlayModule.agenda,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.createEvent,
      abilityPhrase: 'criar um compromisso na agenda',
      keywords: [
        'marcar',
        'marca',
        'agendar',
        'agenda um',
        'agenda uma',
        'criar evento',
        'cria um evento',
        'criar compromisso',
        'novo evento',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'title': {'type': 'string'},
          'start': {'type': 'string', 'format': 'date-time'},
          'end': {'type': 'string', 'format': 'date-time'},
          'location': {'type': 'string'},
          'notes': {'type': 'string'},
        },
        'required': ['title', 'start'],
      },
      description: 'Cria um compromisso após confirmação explícita.',
    ),
    // FASE 3 — escrita operacional multimódulo. Keywords vazias de propósito: a
    // seleção determinística legada nunca deve capturar um turno de escrita;
    // quem escolhe a ferramenta é o reasoner do Agent Core. Toda execução passa
    // pelo Write Guard (confirmação) e por read-back antes de reportar sucesso.
    PlayToolDefinition(
      id: 'client.createClient',
      wireName: 'create_client',
      module: PlayModule.client,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.createClient,
      abilityPhrase: 'cadastrar um cliente',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'name': {'type': 'string'},
          'type': {'type': 'string', 'enum': ['individual', 'company']},
          'phone': {'type': 'string'},
          'whatsApp': {'type': 'string'},
          'email': {'type': 'string'},
          'document': {'type': 'string'},
          'notes': {'type': 'string'},
        },
        'required': ['name'],
      },
      description:
          'Cadastra um novo cliente. Executada somente após confirmação e '
          'verificada por leitura de volta.',
    ),
    PlayToolDefinition(
      id: 'client.updateClient',
      wireName: 'update_client',
      module: PlayModule.client,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.updateClient,
      abilityPhrase: 'atualizar os dados de um cliente',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'clientId': {'type': 'string'},
          'clientNameContains': {'type': 'string'},
          'name': {'type': 'string'},
          'phone': {'type': 'string'},
          'whatsApp': {'type': 'string'},
          'email': {'type': 'string'},
          'notes': {'type': 'string'},
        },
      },
      description:
          'Atualiza telefone, WhatsApp, e-mail ou nome de um cliente '
          'existente, localizado por id ou pelo nome. Executada somente após '
          'confirmação e verificada por leitura de volta.',
    ),
    PlayToolDefinition(
      id: 'equipment.updateEquipment',
      wireName: 'update_equipment',
      module: PlayModule.equipment,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.updateEquipment,
      abilityPhrase: 'atualizar um equipamento do estoque',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'equipmentId': {'type': 'string'},
          'equipmentNameContains': {'type': 'string'},
          'status': {
            'type': 'string',
            'enum': ['available', 'reserved', 'maintenance', 'inactive'],
          },
          'totalQuantity': {'type': 'integer'},
        },
      },
      description:
          'Atualiza o status operacional e/ou a quantidade total de um item do '
          'estoque, localizado por id ou nome. Executada somente após '
          'confirmação e verificada por leitura de volta.',
    ),
    // FASE 3 — escrita do módulo de Orçamentos: rascunho apenas. Keywords
    // vazias de propósito (mesma regra dos demais writes): quem escolhe a
    // ferramenta é o reasoner, e toda execução passa pelo Write Guard
    // (confirmação) + leitura de volta antes de reportar sucesso.
    PlayToolDefinition(
      id: 'quote.createQuote',
      wireName: 'create_quote',
      module: PlayModule.quote,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.createQuote,
      abilityPhrase: 'criar um orçamento',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'clientDisplayName': {'type': 'string'},
          'clientType': {
            'type': 'string',
            'enum': ['individual', 'company'],
          },
          'eventName': {'type': 'string'},
          'eventType': {'type': 'string'},
          'eventDate': {'type': 'string', 'format': 'date'},
          'guestCount': {'type': 'integer'},
          'items': {
            'type': 'array',
            'items': {
              'type': 'object',
              'properties': {
                'name': {'type': 'string'},
                'catalogItemId': {
                  'type': 'string',
                  'description':
                      'ID do item no catálogo, exatamente como devolvido pela '
                      'leitura: o campo `id` de search_catalog ou o '
                      '`catalogItemId` de list_quote_equipment. Preserva o '
                      'vínculo comercial ao reproduzir um orçamento. Nunca '
                      'invente nem altere o id; se não houver, omita.',
                },
                'description': {'type': 'string'},
                'unit': {'type': 'string'},
                'quantity': {'type': 'number'},
                'unitPriceCents': {
                  'type': 'integer',
                  'description':
                      'Preço unitário em CENTAVOS (40000 = R\$ 400,00). '
                      'OBRIGATÓRIO: se você não sabe o preço, não chame esta '
                      'ferramenta — leia o orçamento de origem ou pergunte ao '
                      'usuário. Item sem preço é recusado.',
                },
                'packageComponents': {
                  'type': 'array',
                  'description':
                      'Somente para itens que são PACOTE: a composição exata '
                      'devolvida por list_quote_equipment (`components`). '
                      'Repassar a composição mantém a hierarquia item → '
                      'pacote → componentes igual à do orçamento de origem. '
                      'Não preencha para itens simples.',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'name': {'type': 'string'},
                      'catalogItemId': {'type': 'string'},
                      'unit': {'type': 'string'},
                      'typeLabel': {'type': 'string'},
                      'categoryLabel': {'type': 'string'},
                      'quantityPerPackage': {'type': 'number'},
                    },
                    'required': ['name', 'quantityPerPackage'],
                  },
                },
              },
              'required': ['name', 'unitPriceCents'],
            },
          },
          'discountCents': {'type': 'integer'},
          'freightCents': {'type': 'integer'},
          'notes': {'type': 'string'},
          // Identidade explícita da operação. Quando informada, nomeia a
          // operação: repetir o mesmo valor retoma o MESMO rascunho, e dois
          // valores diferentes criam propostas independentes mesmo que todos os
          // campos comerciais sejam idênticos. Ausente, a identidade é derivada
          // da proposta inteira (sem o dia do relógio). Obrigatória, na prática,
          // para CLONAGEM: uma cópia deliberada é uma operação nova, mesmo que
          // o conteúdo seja igual ao de um orçamento já existente.
          'operationId': {
            'type': 'string',
            'description':
                'Nome estável da operação. Use um valor novo e único quando o '
                'usuário pedir para COPIAR/DUPLICAR um orçamento existente '
                '(ex.: "copy-<numero-do-orcamento>"), para que a cópia não seja '
                'confundida com uma repetição da proposta original. Repita o '
                'mesmo valor apenas ao retomar a mesma operação.',
          },
        },
        'required': ['clientDisplayName', 'items'],
      },
      description:
          'Cria um orçamento em rascunho para um cliente (com ou sem cadastro '
          'fiscal), com itens e valores. Cada item de `items` exige `name`, '
          '`quantity` e `unitPriceCents` (inteiro em CENTAVOS), além de `unit`. '
          'O total NÃO é informado: é calculado como `Σ (quantity × '
          'unitPriceCents) − discountCents + freightCents`. Para repetir um '
          'orçamento existente, leia primeiro os itens e o desconto reais '
          '(get_quote ou list_quote_equipment) e reenvie os mesmos itens '
          'discriminados com o mesmo `discountCents` — é assim, e só assim, que '
          'o total coincide. Ao reproduzir, repasse também `catalogItemId` e, '
          'nos pacotes, `packageComponents` exatamente como foram lidos: a '
          'cópia precisa continuar sendo o mesmo item do catálogo, com a mesma '
          'composição, e não um item de nome livre. '
          'NUNCA chame esta ferramenta com itens sem preço: '
          'um `unitPriceCents` ausente é recusado, porque gravaria um orçamento '
          'de R\$ 0,00. Se não souber um preço, leia o orçamento de origem ou '
          'pergunte ao usuário — não invente. Nunca distribua um total '
          'arbitrário entre itens nem reduza vários itens a um item fechado sem '
          'o usuário pedir isso expressamente. Executada somente após '
          'confirmação e verificada por leitura de volta. Nunca aprova, envia '
          'ou fatura.',
    ),
    // IMG-1 — geração de imagem no chat. Keywords vazias de propósito: quem
    // escolhe a ferramenta é o reasoner (mesma regra dos demais writes).
    //
    // `module` é `quote` de propósito. O catálogo exige um módulo do ERP, e a
    // geração de imagem **não** toca nenhum: inventar um módulo "visual" criaria
    // um valor de enum sem dados por trás, só para satisfazer o modelo. O
    // conceito visual é um artefato do orçamento (é o que o módulo de
    // visualização já renderiza), então é ali que ele é declarado.
    PlayToolDefinition(
      id: 'visual.generateImage',
      wireName: 'generate_image',
      module: PlayModule.quote,
      kind: PlayToolKind.write,
      capability: PlayToolCapability.generateImage,
      abilityPhrase: 'gerar uma imagem',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'prompt': {
            'type': 'string',
            'description':
                'Descrição visual completa e autossuficiente do que deve '
                'aparecer na imagem (cena, ambiente, iluminação, paleta, '
                'estilo). Escreva em português; detalhe é bem-vindo.',
          },
        },
        'required': ['prompt'],
      },
      description:
          'Gera uma IMAGEM a partir de uma descrição textual e a exibe na '
          'conversa. Use SOMENTE quando o usuário pedir uma imagem, uma arte, '
          'um mockup, um conceito visual ou "como ficaria". NÃO gera imagem de '
          'relatório, tabela ou documento — para esses, responda em texto. '
          'Executada somente após confirmação explícita do custo.',
    ),
    PlayToolDefinition(
      id: 'quote.searchQuotes',
      wireName: 'search_quotes',
      module: PlayModule.quote,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredQuoteRead,
      abilityPhrase: 'consultar seus orçamentos',
      keywords: [
        'orcamento',
        'orçamento',
        'orcamentos',
        'orçamentos',
        'proposta',
        'propostas',
        'cotacao',
        'cotação',
        'aberto',
        'abertos',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'limit': {
            'type': 'integer',
            'description': 'Quantos orçamentos devolver (ex.: 5).',
          },
          'status': {
            'type': 'string',
            'description': 'Status exato: draft, sent, approved, rejected…',
          },
          'clientNameContains': {
            'type': 'string',
            'description': 'Trecho do nome do cliente.',
          },
          'numberContains': {
            'type': 'string',
            'description': 'Trecho do número público (ORC-AAAA-NNNN).',
          },
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
        },
      },
      description:
          'Lista os orçamentos do mais recente para o mais antigo. Filtros '
          'opcionais: status, nome do cliente e período (dateFrom/dateTo). Sem '
          'filtro nenhum devolve os últimos orçamentos cadastrados — use para '
          '"últimos orçamentos", "orçamentos recentes" ou "orçamentos do '
          'cliente X". Não exige número nem id. Cada registro traz o valor do '
          'orçamento em `totalCents` (inteiro, em CENTAVOS: 450000 = R\$ '
          '4.500,00) e em `totalBRL` (já formatado, ex.: "R\$ 4.500,00"), além '
          'de número, status, cliente, nome e data do evento. Use estes valores '
          'para responder perguntas ANALÍTICAS sobre os orçamentos retornados '
          '— maior valor, menor valor, comparações, ranking e somas. Compare '
          '`totalCents` como número, nunca como texto. Cada registro traz '
          'também `subtotalCents`, `discountCents` e `freightCents` (centavos) '
          'e a contagem de itens em `itemsCount`. Esta listagem NÃO traz o '
          'detalhamento de linha: para os itens com preço unitário de um '
          'orçamento específico, use get_quote ou list_quote_equipment.',
    ),
    PlayToolDefinition(
      id: 'quote.getQuote',
      wireName: 'get_quote',
      module: PlayModule.quote,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredQuoteRead,
      abilityPhrase: 'abrir um orçamento pelo número',
      keywords: ['orc-', 'orcamento numero', 'orçamento número'],
      parameters: {
        'type': 'object',
        'properties': {
          'publicNumber': {'type': 'string', 'pattern': 'ORC-[0-9-]+'},
        },
        'required': ['publicNumber'],
      },
      description:
          'Resumo estruturado de um orçamento pelo número público '
          '(ORC-AAAA-NNNN) informado pelo usuário. Além do número, status, '
          'cliente, evento e `totalCents`/`totalBRL`, devolve o detalhamento '
          'monetário do orçamento (`subtotalCents`, `discountCents`, '
          '`freightCents`, `itemsSubtotalCents` — inteiros em centavos) e, por '
          'ser uma consulta de um único orçamento, a lista completa de itens em '
          '`itemsSummary` (JSON com nome, unidade, quantidade, `unitPriceCents` '
          'e `lineTotalCents` de cada item). Use esta ferramenta para obter os '
          'valores reais de um orçamento — inclusive para repeti-lo ou conferir '
          'somas — sem pedir que o usuário digite preços. Quando o usuário não '
          'citou o número, use search_quotes ou find_quote primeiro.',
    ),
    // FASE 2 — missão cross-module. Keyword vazia de propósito: a seleção
    // determinística legada não deve capturar estes turnos; quem escolhe a
    // ferramenta é o reasoner do Agent Core.
    PlayToolDefinition(
      id: 'quote.findQuote',
      wireName: 'find_quote',
      module: PlayModule.quote,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredQuoteRead,
      abilityPhrase: 'localizar um orçamento por cliente, evento ou data',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'limit': {
            'type': 'integer',
            'description': 'Quantos orçamentos devolver (ex.: 5).',
          },
          'clientContains': {
            'type': 'string',
            'description': 'Trecho do nome do cliente.',
          },
          'eventContains': {
            'type': 'string',
            'description':
                'Trecho do nome do evento (ex.: "casamento de sábado").',
          },
          'quoteNumber': {
            'type': 'string',
            'description': 'Número público exato (ORC-AAAA-NNNN).',
          },
          'status': {
            'type': 'string',
            'description': 'Status exato: draft, sent, approved, rejected…',
          },
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
        },
      },
      description:
          'Localiza orçamentos por cliente, nome do evento, número público, '
          'status ou data do evento. Aceita a frase do usuário como referência '
          '(ex.: "casamento de sábado"). Devolve o número público usado pelas '
          'outras ferramentas de missão, além de `subtotalCents`, '
          '`discountCents`, `freightCents` e `totalCents` (centavos) por '
          'orçamento — o suficiente para saber que existe desconto. Para os '
          'itens e seus preços unitários, use get_quote (um orçamento) ou '
          'list_quote_equipment.',
    ),
    PlayToolDefinition(
      id: 'client.searchClient',
      wireName: 'search_client',
      module: PlayModule.client,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredClientRead,
      abilityPhrase: 'consultar seus clientes',
      keywords: [
        'cliente',
        'clientes',
        'telefone do cliente',
        'contato do cliente',
        'quem e o cliente',
        'quem é o cliente',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'nameContains': {'type': 'string'},
          'id': {'type': 'string'},
        },
      },
      description: 'Clientes por nome ou identificador allowlistado.',
    ),
    PlayToolDefinition(
      id: 'equipment.queryInventory',
      wireName: 'query_inventory',
      module: PlayModule.equipment,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredEquipmentRead,
      abilityPhrase: 'consultar seu estoque',
      keywords: [
        'estoque',
        'equipamento',
        'equipamentos',
        'inventario',
        'inventário',
        'manutencao',
        'manutenção',
        'indisponivel',
        'indisponível',
        'alugado',
        'reservado',
        'quantos',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'status': {'type': 'string'},
          'nameContains': {'type': 'string'},
        },
      },
      description: 'Equipamentos por status, manutenção ou nome.',
    ),
    // OMO-1 — Catálogo comercial, somente LEITURA.
    //
    // É a única fonte de preço unitário do ERP: o estoque guarda
    // disponibilidade, nunca preço. Sem esta tool o agente não tinha como
    // descobrir quanto cobrar e gravava R$ 0,00 no orçamento.
    PlayToolDefinition(
      id: 'catalog.searchCatalog',
      wireName: 'search_catalog',
      module: PlayModule.catalog,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredCatalogRead,
      abilityPhrase: 'consultar seu catálogo e os preços cadastrados',
      keywords: [
        'catalogo',
        'catálogo',
        'tabela de precos',
        'tabela de preços',
        'quanto custa',
        'quanto cobrar',
        'valor unitario',
        'valor unitário',
        'preco cadastrado',
        'preço cadastrado',
        'preco de tabela',
        'preço de tabela',
        'item de catalogo',
        'item de catálogo',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'nameContains': {'type': 'string'},
          'type': {'type': 'string'},
          'active': {'type': 'boolean'},
          'limit': {'type': 'integer'},
        },
      },
      description:
          'Itens e pacotes do catálogo com preço unitário cadastrado '
          '(priceCents). Use antes de montar orçamento. priceStatus=missing '
          'significa preço não cadastrado: pergunte ao usuário, nunca assuma '
          'R\$ 0,00.',
    ),
    // FASE 2 — missão cross-module (Estoque). Keyword vazia: a seleção
    // determinística legada não deve capturar estes turnos.
    PlayToolDefinition(
      id: 'equipment.listQuoteEquipment',
      wireName: 'list_quote_equipment',
      module: PlayModule.equipment,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredEquipmentRead,
      abilityPhrase: 'ver os equipamentos previstos em um orçamento',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'quoteNumber': {'type': 'string'},
          'quoteId': {'type': 'string'},
        },
      },
      description:
          'Lista os itens reais de um orçamento (o mesmo conteúdo de "Itens do '
          'orçamento" mostrado na tela), pelo número público ou id. Cada item '
          'traz nome, quantidade, unidade, o preço unitário em `unitPriceCents` '
          'e o total da linha em `lineTotalCents` (inteiros em CENTAVOS: 40000 '
          '= R\$ 400,00); itens do tipo pacote trazem também `isPackage: true` '
          'e a lista `components` com os itens incluídos no pacote (nome, '
          'quantidade por pacote e quantidade total — o preço do pacote fica '
          'na própria linha). A resposta inclui ainda o resumo monetário do '
          'orçamento: `subtotalCents` e `discountCents` (o abatimento '
          'aplicado) e `totalCents`. Use sempre que o usuário perguntar quais '
          'itens, equipamentos ou pacotes estão em um orçamento ou evento, e '
          'sempre que precisar dos preços para repetir, copiar ou conferir um '
          'orçamento: estes valores vêm do banco, nunca precisam ser '
          'perguntados ao usuário nem estimados. Nunca responda que o orçamento '
          'não tem itens sem antes chamar esta ferramenta: `totalItems` é a '
          'contagem real de itens.',
    ),
    PlayToolDefinition(
      id: 'equipment.checkAvailability',
      wireName: 'check_equipment_availability',
      module: PlayModule.equipment,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredEquipmentRead,
      abilityPhrase: 'verificar a disponibilidade real do estoque',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'equipmentNames': {
            'type': 'string',
            'description':
                'Nomes separados por vírgula; vazio = todo o estoque.',
          },
        },
      },
      description:
          'Disponibilidade calculada (estoque próprio x demanda de orçamentos '
          'que se sobrepõem). Devolve por item total, reservado, disponível e '
          'nível, além da lista de itens sem saldo.',
    ),
    // CP-4 — Contratos, somente LEITURA. Não há tool de escrita: o assistente
    // não cria, edita, aprova, cancela nem altera contrato. As palavras-chave
    // são as mesmas que antes viviam em `pendingTopics`, para que a pergunta que
    // recebia "ainda não está conectado" passe a ser respondida com dado real.
    PlayToolDefinition(
      id: 'contract.searchContracts',
      wireName: 'search_contracts',
      module: PlayModule.contract,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredContractRead,
      abilityPhrase: 'consultar seus contratos',
      keywords: [
        'contrato',
        'contratos',
        'meus contratos',
        'status do contrato',
        'vigencia',
        'vigência',
        'assinado',
        'assinatura do contrato',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'status': {'type': 'string'},
          'numberContains': {'type': 'string'},
        },
      },
      description: 'Contratos por status, número ou orçamento de origem.',
    ),
    PlayToolDefinition(
      id: 'contract.getContract',
      wireName: 'get_contract',
      module: PlayModule.contract,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredContractRead,
      abilityPhrase: 'abrir um contrato pelo número',
      keywords: ['ctr-', 'contrato numero', 'contrato número'],
      parameters: {
        'type': 'object',
        'properties': {
          'publicNumber': {'type': 'string', 'pattern': 'CTR-[0-9-]+'},
        },
        'required': ['publicNumber'],
      },
      description: 'Resumo estruturado de um contrato pelo número.',
    ),
    // FASE 2 — missão cross-module (Contratos). Keyword vazia.
    PlayToolDefinition(
      id: 'contract.forQuote',
      wireName: 'check_event_contract',
      module: PlayModule.contract,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredContractRead,
      abilityPhrase: 'ver o contrato vinculado ao evento',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'quoteNumber': {'type': 'string'},
          'quoteId': {'type': 'string'},
          'clientContains': {'type': 'string'},
          'eventContains': {'type': 'string'},
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
        },
      },
      description:
          'Localiza o contrato vinculado a um evento, por número do orçamento '
          'ou por cliente/evento/data. Devolve número, status e assinatura.',
    ),
    // CP-5 — Operações (lotes), somente LEITURA. Não há tool de escrita: o
    // assistente não cria lote, não avança status, não registra movimentação e
    // não fecha checklist. As palavras-chave são as mesmas que antes viviam em
    // `pendingTopics`, para que a pergunta que recebia "ainda não está
    // conectado" passe a ser respondida com dado real.
    PlayToolDefinition(
      id: 'operations.searchLots',
      wireName: 'search_lots',
      module: PlayModule.operationalLot,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredOperationalLotRead,
      abilityPhrase: 'consultar suas operações',
      keywords: [
        'lote',
        'lotes',
        'operacao',
        'operação',
        'operacoes',
        'operações',
        'montagem do lote',
        'status do lote',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'status': {'type': 'string'},
          'numberContains': {'type': 'string'},
        },
      },
      description: 'Lotes operacionais por status, número ou orçamento.',
    ),
    PlayToolDefinition(
      id: 'operations.getLot',
      wireName: 'get_lot',
      module: PlayModule.operationalLot,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredOperationalLotRead,
      abilityPhrase: 'abrir um lote pelo número',
      keywords: ['lot-', 'lote numero', 'lote número'],
      parameters: {
        'type': 'object',
        'properties': {
          'publicNumber': {'type': 'string', 'pattern': 'LOT-[0-9-]+'},
        },
        'required': ['publicNumber'],
      },
      description: 'Resumo estruturado de um lote operacional pelo número.',
    ),
    // CP-5 — Logística (frota), somente LEITURA. Não há tool de escrita: o
    // assistente não cadastra veículo, não muda status e não vincula veículo a
    // orçamento.
    PlayToolDefinition(
      id: 'logistics.searchVehicles',
      wireName: 'search_vehicles',
      module: PlayModule.vehicle,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredVehicleRead,
      abilityPhrase: 'consultar sua logística',
      keywords: [
        'veiculo',
        'veículo',
        'veiculos',
        'veículos',
        'transporte',
        'logistica',
        'logística',
        'frete',
        'caminhao',
        'caminhão',
        'frota',
      ],
      parameters: {
        'type': 'object',
        'properties': {
          'status': {'type': 'string'},
          'plateContains': {'type': 'string'},
        },
      },
      description: 'Veículos da frota por status, placa ou descrição.',
    ),
    PlayToolDefinition(
      id: 'logistics.getVehicle',
      wireName: 'get_vehicle',
      module: PlayModule.vehicle,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredVehicleRead,
      abilityPhrase: 'abrir um veículo pela placa',
      keywords: ['placa', 'veiculo com a placa', 'veículo com a placa'],
      parameters: {
        'type': 'object',
        'properties': {
          'plate': {'type': 'string'},
        },
        'required': ['plate'],
      },
      description: 'Resumo estruturado de um veículo pela placa.',
    ),
    // FASE 4B — missão: ligar o evento ao seu lote operacional e aos veículos
    // planejados. Keyword vazia de propósito, como nas demais tools de missão:
    // quem escolhe a ferramenta é o reasoner do Agent Core, nunca a seleção
    // determinística legada. Somente LEITURA: nada aqui cria, altera ou fecha
    // lote, nem vincula veículo.
    PlayToolDefinition(
      id: 'operations.listEventLots',
      wireName: 'list_event_lots',
      module: PlayModule.operationalLot,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredOperationalLotRead,
      abilityPhrase: 'ver o lote operacional vinculado ao evento',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'quoteNumber': {'type': 'string'},
          'quoteId': {'type': 'string'},
          'clientContains': {'type': 'string'},
          'eventContains': {'type': 'string'},
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
        },
      },
      description:
          'Lê o(s) lote(s) operacionais vinculados a um evento, por número do '
          'orçamento ou por cliente/evento/data. Devolve número e status de '
          'cada lote.',
    ),
    PlayToolDefinition(
      id: 'logistics.listEventVehicles',
      wireName: 'list_event_vehicles',
      module: PlayModule.vehicle,
      kind: PlayToolKind.read,
      capability: PlayToolCapability.structuredVehicleRead,
      abilityPhrase: 'ver os veículos planejados para o evento',
      keywords: [],
      parameters: {
        'type': 'object',
        'properties': {
          'quoteNumber': {'type': 'string'},
          'quoteId': {'type': 'string'},
          'clientContains': {'type': 'string'},
          'eventContains': {'type': 'string'},
          'dateFrom': {'type': 'string', 'format': 'date'},
          'dateTo': {'type': 'string', 'format': 'date'},
        },
      },
      description:
          'Lê os veículos planejados para um evento, por número do orçamento '
          'ou por cliente/evento/data. Devolve placa, descrição e status de '
          'cada veículo.',
    ),
  ];

  /// Modules the product will cover but that are **not** connected yet.
  ///
  /// Used for one purpose only: when a user asks about one of these, the
  /// conversation can say that this part is not connected instead of implying
  /// the data does not exist. Never used for execution, never for planning.
  /// Entries leave this list as CP-3/CP-4/CP-5 wire each module.
  static const Map<PlayModule, List<String>> pendingTopics = {
    PlayModule.financialEntry: [
      'financeiro',
      'financas',
      'finanças',
      'caixa',
      'a receber',
      'receber',
      'recebiveis',
      'recebíveis',
      'recebimento',
      'a pagar',
      'pagar',
      'pagamento',
      'pagamentos',
      'despesa',
      'despesas',
      'fluxo de caixa',
      'faturamento do mes',
      'balanco',
      'balanço',
      'quanto entrou',
      'quanto saiu',
    ],
    PlayModule.invoice: [
      'nota fiscal',
      'fatura',
      'faturas',
      'faturamento',
      'nf',
      'nfse',
      'nfs-e',
      'cobranca',
      'cobrança',
    ],
    PlayModule.team: ['equipe', 'time', 'equipes', 'quem vai trabalhar'],
  };

  /// Tools currently enabled by [capabilities].
  List<PlayToolDefinition> enabledFor(AssistantCapabilities capabilities) =>
      tools
          .where((tool) => tool.capability.isEnabled(capabilities))
          .toList(growable: false);

  /// Deterministic match between a user turn and a catalogue tool.
  ///
  /// Chooses the tool with the most keyword hits; ties break by catalogue
  /// order, so the result never depends on map iteration. When two tools of the
  /// same module match (agenda query vs availability) the more specific keyword
  /// wins by count, which is what a person means.
  PlayToolMatch? match(String text, {AssistantCapabilities? capabilities}) {
    final folded = _fold(text);
    if (folded.trim().isEmpty) return null;

    PlayToolMatch? best;
    for (final tool in tools) {
      final hits = <String>[
        for (final keyword in tool.keywords)
          if (_matches(folded, keyword)) keyword,
      ];
      if (hits.isEmpty) continue;
      if (best == null || hits.length > best.matchedKeywords.length) {
        best = PlayToolMatch(tool: tool, matchedKeywords: hits);
      }
    }
    return best;
  }

  /// Topic match against modules that are not connected yet.
  PlayModule? matchPendingTopic(String text) {
    final folded = _fold(text);
    if (folded.trim().isEmpty) return null;
    for (final entry in pendingTopics.entries) {
      for (final keyword in entry.value) {
        if (_matches(folded, keyword)) return entry.key;
      }
    }
    return null;
  }

  /// Short noun phrase for each module, so several reads collapse into one
  /// readable sentence instead of a list of near-identical verbs.
  static String moduleObjectPhrase(PlayModule module) => switch (module) {
    PlayModule.agenda => 'sua agenda',
    PlayModule.quote => 'seus orçamentos',
    PlayModule.client => 'seus clientes',
    PlayModule.contract => 'seus contratos',
    PlayModule.catalog => 'seu catálogo',
    PlayModule.equipment => 'seu estoque',
    PlayModule.team => 'sua equipe',
    PlayModule.operationalLot => 'suas operações',
    PlayModule.vehicle => 'sua logística',
    PlayModule.financialEntry => 'seu financeiro',
    PlayModule.invoice => 'seu faturamento',
  };

  /// Natural list of the reads the DJ can do right now, as the continuation of
  /// "Posso …": `consultar sua agenda, seus orçamentos e seu estoque`.
  ///
  /// Derived from the enabled tools, so turning a capability off removes the
  /// promise from the sentence instead of leaving a lie behind.
  String readAbilitiesSentence(AssistantCapabilities capabilities) {
    final modules = <PlayModule>[];
    for (final tool in enabledFor(capabilities)) {
      if (tool.kind.isWrite) continue;
      if (modules.contains(tool.module)) continue;
      modules.add(tool.module);
    }
    if (modules.isEmpty) return '';
    final objects = _joinPhrases([
      for (final module in modules) moduleObjectPhrase(module),
    ]);
    return 'consultar $objects';
  }

  /// Things the DJ can change, always after explicit confirmation.
  List<String> writeAbilities(AssistantCapabilities capabilities) => [
    for (final tool in enabledFor(capabilities))
      if (tool.kind.isWrite) tool.abilityPhrase,
  ];

  /// The colon-list clause: `consultar sua agenda, seus orçamentos e criar um
  /// compromisso na agenda, com sua confirmação`.
  ///
  /// Reads and writes in one clause, for the surfaces that enumerate abilities
  /// after a colon instead of in full sentences.
  String abilitiesClause(AssistantCapabilities capabilities) {
    final parts = <String>[];
    final reads = readAbilitiesSentence(capabilities);
    if (reads.isNotEmpty) parts.add(reads);
    for (final write in writeAbilities(capabilities)) {
      parts.add('$write, com sua confirmação');
    }
    return _joinPhrases(parts);
  }

  /// The full offer sentence: `Posso consultar sua agenda e seus clientes. E,
  /// com sua confirmação, posso criar um compromisso na agenda.`
  ///
  /// Single source for every surface that tells the user what the DJ can do —
  /// the fallback, the introduction and the capability answer — so a capability
  /// turned off disappears from all of them at once.
  String offerSentence(AssistantCapabilities capabilities) {
    final reads = readAbilitiesSentence(capabilities);
    final writes = writeAbilities(capabilities);
    final parts = <String>[];
    if (reads.isNotEmpty) parts.add('Posso $reads.');
    if (writes.isNotEmpty) {
      parts.add('E, com sua confirmação, posso ${_joinPhrases(writes)}.');
    }
    return parts.join(' ');
  }

  /// PT-BR phrase placing a module in a sentence: `na sua agenda`,
  /// `nos seus orçamentos`, `nas suas operações`.
  static String moduleInPhrase(PlayModule module) {
    final object = moduleObjectPhrase(module);
    final preposition = switch (object.split(' ').first) {
      'suas' => 'nas ',
      'sua' => 'na ',
      'seus' => 'nos ',
      'seu' => 'no ',
      _ => 'em ',
    };
    return '$preposition$object';
  }

  /// Says a module is not wired yet, with correct gender and number:
  /// "O Financeiro ainda não está conectado ao DJ",
  /// "As Operações ainda não estão conectadas ao DJ".
  ///
  /// Phrasing only — used so the conversation never implies the data is absent
  /// from the company when the module simply is not connected.
  static String disconnectedSentence(PlayModule module) {
    final (subject, verb) = switch (module) {
      PlayModule.operationalLot => ('As Operações', 'estão conectadas'),
      PlayModule.vehicle => ('A Logística', 'está conectada'),
      PlayModule.team => ('A Equipe', 'está conectada'),
      PlayModule.financialEntry => ('O Financeiro', 'está conectado'),
      PlayModule.contract => ('Os Contratos', 'estão conectados'),
      PlayModule.invoice => ('O Faturamento', 'está conectado'),
      PlayModule.catalog => ('O Catálogo', 'está conectado'),
      _ => ('Esse assunto', 'está conectado'),
    };
    return '$subject ainda não $verb ao DJ';
  }

  /// Serializable catalogue snapshot — the shape a tool-calling phase would
  /// hand to a model. Deterministic key order.
  Map<String, Object?> toDeterministicMap() => {
    'tools': [for (final tool in tools) tool.toDeterministicMap()],
    'pendingModules': [for (final module in pendingTopics.keys) module.name],
  };

  /// Folded keywords of [module]'s pending topics — for tests and debug.
  static List<String> pendingKeywordsFor(PlayModule module) =>
      pendingTopics[module] ?? const [];

  static String _joinPhrases(List<String> phrases) {
    if (phrases.isEmpty) return '';
    if (phrases.length == 1) return phrases.first;
    return '${phrases.sublist(0, phrases.length - 1).join(', ')} e '
        '${phrases.last}';
  }

  static bool _matches(String folded, String keyword) {
    final needle = _fold(keyword);
    if (needle.isEmpty) return false;
    if (needle.contains(' ')) return folded.contains(needle);
    return RegExp(
      '(^|[^a-z0-9])${RegExp.escape(needle)}([^a-z0-9]|\$)',
    ).hasMatch(folded);
  }

  /// Accent- and case-insensitive fold. Kept local (and tiny) so the domain
  /// catalogue does not depend on the services layer.
  static String _fold(String text) {
    final lower = text.toLowerCase();
    const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const to = 'aaaaaeeeeiiiiooooouuuucn';
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      final index = from.indexOf(char);
      buffer.write(index >= 0 ? to[index] : char);
    }
    return buffer.toString();
  }
}
