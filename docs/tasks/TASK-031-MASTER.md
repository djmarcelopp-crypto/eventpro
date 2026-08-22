# TASK-031-MASTER — Contratos & Assinaturas (fase MASTER)

## Objetivo

Consolidar a **fase MASTER do módulo Contratos & Assinaturas** do EventPro ERP: a evolução da TASK-031 (MVP) para o fluxo completo **Biblioteca de Cláusulas → Modelos Premium → Cópia ao Contrato → Edição → Pré-visualização → PDF Premium final**.

O PDF do contrato foi **aprovado e fechado pelo PO** (status: **APROVADO PELO PO ✅**), com a composição final da página 4 validada: **Disposições finais → Observações → Assinaturas → Validação do documento → QR Code**, e o espaço vazio tratado como "respiro editorial".

**Branch:** `recovery/eventpro-congelado-aprovado`

**Origem:** após a TASK-031 (MVP de contratos sem PDF/cláusulas), o PO definiu o fluxo MASTER de contratos: o orçamento gera o contrato, o contrato copia cláusulas aplicáveis (Biblioteca/Modelo), permite edição e reordenação, pré-visualiza o documento real e gera o PDF final com identidade visual Premium — mantendo `ContractClauses` como fonte única de verdade.

## Arquitetura do fluxo (MASTER)

```text
Biblioteca de Cláusulas (ContractClauseLibrary — 16 cláusulas profissionais)
      │  seed idempotente no bootstrap
      ▼
Modelos Premium (ContractTemplate + ContractTemplateClause — 6 modelos)
      │  composição/ordem + obrigatoriedade; texto nunca duplicado
      ▼
Orçamento → Criação do Contrato (ContractService.create)
      │  CÓPIA automática das cláusulas aplicáveis (sem duplicação)
      ▼
ContractClauses (cópias independentes — fonte única de verdade)
      │  edição / reordenação / remoção / adição (específica ou da biblioteca)
      ▼
Pré-visualização = MESMO documento real (ContractPdfPreviewScreen)
      ▼
PDF Final (ContractPdfDocumentBuilder — 4 páginas Premium)
      ▼
filePath persistido → Visualização → Marcar como Enviado → Assinado (congelado)
```

### Camadas

- **Domínio puro:** `Contract`, `ContractTemplate`, `ContractTemplateCategory`, `ContractTemplateClause`, `ContractClause`, `ContractClauseLibraryItem`, `ContractClauseApplicability`, `ContractStatus`, Result Objects e validators.
- **Persistência:** tabelas Drift `contract_clause_library`, `contract_clauses`, `contract_template_clauses` + colunas novas em `contract_templates`; DAOs; mappers; `Drift*Repository`.
- **Serviços (regras de negócio):** `ContractService` (cópia automática), `ContractTemplateService` (CRUD/duplicação/seed), `ContractClauseService` (CRUD + reordenação + política de edição), `ContractClauseLibraryService` (CRUD + seed), `ContractRecommendedClausesResolver` (fonte única de recomendação), `ContractWorkflowService` (matriz de status).
- **Providers/UI:** `contractClauseProvider`, `contractClauseLibraryProvider`, `contractTemplateProvider`, `contractPdf*Provider`; telas Biblioteca, Modelos, Detalhe, Editor, Pré-visualização.
- **PDF:** `ContractPdfGeneratorService` (dados reais) → `ContractPdfDocumentBuilder` (4 páginas Premium) → exportação/abertura/`filePath`.
- **Carregamento:** seed da Biblioteca e dos Modelos no `appBootstrapProvider` (idempotente); listas sob demanda via `AsyncNotifier`.

## Checkpoints

| Fase | Descrição | Status |
|------|-----------|--------|
| Cláusulas do contrato + Biblioteca | Schema v16→v17: `contract_clause_library` + `contract_clauses` | ✅ Concluído |
| Biblioteca enriquecida | Schema v17→v18: colunas `applicability` + `summary` | ✅ Concluído |
| Modelos de Contrato Premium | Schema v18→v19: `category` + `sortOrder` em templates + `contract_template_clauses` | ✅ Concluído |
| Fluxo Master (cópia automática) | `ContractService.create` + `ContractRecommendedClausesResolver` | ✅ Concluído |
| Editor de contrato | Edição/reordenação/remoção/adição de cláusulas | ✅ Concluído |
| Detalhe inteligente | Ações por estado + "Adicionar cláusulas recomendadas" | ✅ Concluído |
| PDF Premium | 4 páginas, numeração dinâmica, QR de validação | ✅ Concluído |
| Correção de numeração | Remoção da cláusula fixa; `_clauseOrdinal` dinâmico | ✅ Concluído |
| Refinamento visual página 4 | Disposições → Observações → Assinaturas → Validação → QR | ✅ Concluído |
| Review Pack final | Documentação + evidências + verificação completa | ✅ Concluído |

### Cláusulas do contrato + Biblioteca ✅

- Tabelas `contract_clause_library` e `contract_clauses` (schema **16 → 17**).
- `ContractClause` é sempre uma **CÓPIA** do texto, com `sourceLibraryId` rastreando a origem (nunca link mutável).
- `contract_clauses` com índice `(contractId, position)`; FK `sourceLibraryId` **SET NULL**.
- `ContractClauseEditPolicy`: RASCUNHO/GERADO editável; ENVIADO bloqueado; ASSINADO congelado.

### Biblioteca enriquecida ✅

- Schema **17 → 18**: colunas `applicability` (default `todos`) e `summary` (nullable) em `contract_clause_library`.
- Migração estrita `from == 17` para colunas; `createTable` da v17 já inclui a definição atual em saltos.
- `ContractClauseApplicability`: `todos` / `casamento` / `quinze_anos` / `corporativo` / `show` / `formatura` / `outro`.

### Modelos de Contrato Premium ✅

- Schema **18 → 19**: colunas `category` e `sortOrder` em `contract_templates` (migração estrita `from == 18`) + tabela `contract_template_clauses` (via `from <= 18`).
- `ContractTemplateCategory`: `geral` / `casamento` / `quinze_anos` / `corporativo` / `show` / `formatura` / `outro`.
- `ContractTemplateClause` referencia a biblioteca (`libraryClauseId`) com `position` e `isMandatory` — o texto nunca é duplicado no modelo.
- Seed idempotente: 6 modelos Premium (Geral, Casamento, Aniversário/15 Anos, Evento Corporativo, Show/Produção, Formatura) referenciando as 16 cláusulas.
- `ContractTemplateService`: CRUD, duplicação ("(cópia)"), seed `seedIfMissing` por id estável.

### Fluxo Master (cópia automática) ✅

Regras obrigatórias do PO:

1. **Cópia automática sem duplicação** — ao criar um contrato, copiar as cláusulas recomendadas **somente se o contrato ainda não possuir nenhuma**; nunca duplicar cláusulas já persistidas.
2. **Respeitar o modelo** — quando o contrato tem `templateId`, usar EXATAMENTE a composição do modelo (ordem das referências).
3. **Sem modelo** — usar `ContractRecommendedClausesResolver`: mapeia o tipo de evento do orçamento para a categoria e usa o modelo ativo da categoria ou o fallback da biblioteca "Todos" + categoria.
4. **Contrato = única fonte de verdade** após a criação.

### Editor de contrato ✅

- Dados comerciais (cliente, evento, data, horário, local, valor, forma de pagamento) vindos do orçamento em **modo somente leitura**, com atalho ao orçamento de origem.
- Campo editável próprio: Observações (`Contract.notes`).
- Cláusulas: número, título, resumo (curto da biblioteca quando aplicável), origem (Library / Library • Edited / Específica); ações [Editar][↑][↓][Remover]; [＋ Adicionar específica] e [＋ Adicionar da biblioteca].
- Edição de cláusula com persistência imediata e independência total da Biblioteca/Modelo.
- `[PRÉ-VISUALIZAR PDF]` e `[GERAR PDF FINAL]` a partir do mesmo documento real.

### Detalhe inteligente ✅

- Ações por estado: `[EDITAR CONTRATO]`, `[PRÉ-VISUALIZAR PDF]`, `[GERAR PDF]`, `[VER PDF]`, `[MARCAR COMO ENVIADO]`, `[CANCELAR CONTRATO]`.
- Card "CLÁUSULAS DO CONTRATO" **read-only**; quando não há cláusulas, estado honesto "Este contrato ainda não possui cláusulas." + `[ADICIONAR CLÁUSULAS RECOMENDADAS]` com confirmação.
- "VER PDF" abre `filePath` existente; se ausente, orienta a gerar.

### PDF Premium ✅

- `ContractPdfGeneratorService`: usa **exclusivamente** `Contract + Quote + CompanyProfile + ContractClauses persistidas` — nenhum fallback para cláusulas padrão/demo.
- `ContractPdfDocumentBuilder`: A4, papel off-white, grafite, dourado discreto, Playfair nos títulos, linhas finas, paginação editorial (keep-together, widow control, tabela de serviços sem cortar linhas).
- **Numeração dinâmica e sequencial** via `_clauseOrdinal`: posição 1 → `CLÁUSULA PRIMEIRA`, … posição 16 → `CLÁUSULA DÉCIMA SEXTA`, até ordinais compostos; texto introdutório **não numerado** como `INTRODUÇÃO`.
- **Sem cláusula fixa** — o PDF reflete somente as `ContractClauses` persistidas (fonte única).
- Composição da página 4 (aprovada): **Disposições finais → Observações → Assinaturas (CONTRATANTE/CONTRATADA com nome + documento) → VALIDAÇÃO DO DOCUMENTO → QR Code** com número de verificação; espaço vazio tratado como respiro editorial.
- Exportação salva arquivo e persiste `filePath` no contrato; "GERAR PDF FINAL" abre no visualizador padrão.
- Contrato **ASSINADO** congela edição e regeneração.

### Correção de numeração ✅

- Removida a cláusula fixa `"CLÁUSULA PRIMEIRA — DO OBJETO"` que gerava duas cláusulas primeiras no PDF.
- `_roman` substituído por `_clauseOrdinal` (ordinais até NONAGÉSIMA NONA, incluindo DÉCIMA SEXTA, VIGÉSIMA, etc.).
- Bloco de serviços renomeado de "CLÁUSULA SEXTA" para "DA TABELA DE SERVIÇOS" (sem número de cláusula).
- Título/número da cláusula acompanha a posição real após reordenação.

### Refinamento visual página 4 ✅

- Assinaturas com rótulo (CONTRATANTE/CONTRATADA) em dourado acima da linha, nome abaixo, documento formatado (CPF/CNPJ) abaixo do nome.
- QR Code centralizado com hierarquia: "VALIDAÇÃO DO DOCUMENTO" acima, "Número de verificação: CTR-…" abaixo; sem promessa de assinatura digital.
- Distribuição vertical intencional (`spaceBetween`) eliminando espaço morto; tabela de serviços da página 3 com legibilidade melhorada sem aumentar o número de páginas.

## Seed e bootstrap

- `ContractClauseLibrarySeed.seedIfEmpty()` — insere as 16 cláusulas profissionais somente quando a biblioteca está vazia (idempotente).
- `ContractTemplateSeed` — 6 modelos Premium; `ContractTemplateService.seedIfMissing()` insere somente se ainda não existirem (id por estável).
- Chamados no `appBootstrapProvider`, após a hidratação dos módulos base.

## Arquivos principais da fase MASTER

```text
lib/features/contracts/
  contract_clause_library_screen.dart     # Biblioteca (CRUD, busca, filtro)
  contract_template_detail_screen.dart    # Modelo (edição de cláusulas)
  contract_templates_screen.dart          # Modelos (lista)
  contract_detail_screen.dart             # Detalhe inteligente (ações por estado)
  contract_editor_screen.dart             # Editor completo
  contract_pdf_preview_screen.dart        # Pré-visualização = documento real
  data/
    contract_clause_library_seed.dart     # 16 cláusulas profissionais
    contract_template_seed.dart           # 6 modelos Premium
    mappers/                              # clause/clause_library/template_clause
    repositories/                         # interfaces + Drift*
  models/
    contract_clause.dart, contract_clause_library_item.dart,
    contract_clause_applicability.dart, contract_template.dart,
    contract_template_category.dart, contract_template_clause.dart,
    contract_operation_result.dart, contract_clause_operation_result.dart, …
  pdf/
    models/contract_pdf_ready_data.dart
    services/contract_pdf_generator_service.dart
    services/contract_pdf_document_builder.dart
    services/contract_pdf_export_service.dart / _opener / _file_writer / _save_dialog
    services/contract_pdf_logo_loader.dart
    theme/contract_pdf_font_loader.dart / _fonts / _theme
    utils/contract_pdf_formatter.dart / _placeholder_resolver
  providers/
    contract_clause_providers.dart, contract_clause_library_*,
    contract_template_provider.dart, contract_recommended_clauses_provider.dart,
    contract_pdf_providers.dart, contract_workflow_provider.dart, …
  utils/
    contract_service.dart, contract_template_service.dart,
    contract_clause_service.dart, contract_clause_library_service.dart,
    contract_recommended_clauses_resolver.dart, contract_quote_presenter.dart,
    contract_workflow_service.dart, quote_contract_service.dart
  widgets/
    contract_clauses_section.dart, contract_clause_form_dialog.dart,
    contract_*_page_header.dart, contract_status_badge.dart, …

lib/core/database/
  tables.dart              # ContractClauseLibrary, ContractClauses,
                           # ContractTemplateClauses (+ category/sortOrder)
  app_database.dart        # schemaVersion 19; onUpgrade v16→v17, v17→v18, v18→v19
  daos/contract_clause_library_dao.dart
  daos/contract_clauses_dao.dart
  daos/contract_template_clauses_dao.dart

lib/app/providers/app_bootstrap_provider.dart   # seed da biblioteca + modelos
lib/app/router/app_router.dart                  # /contracts/clauses, /contracts/:id/edit,
                                                # /contracts/:id/pdf, /contracts/templates/…

test/features/contracts/                       # unitários, providers, widgets, fakes
  contract_clause_library_screen_test.dart
  contract_detail_screen_test.dart
  contract_editor_screen_test.dart
  contract_template_detail_screen_test.dart
  contract_templates_screen_test.dart
  contracts_screen_test.dart
  quote_contracts_screen_test.dart
  pdf/contract_pdf_generator_test.dart
  pdf/contract_pdf_placeholder_resolver_test.dart
  pdf/contract_template_contract_pdf_integration_test.dart
```

## Rotas novas

```text
/contracts/clauses           Biblioteca de Cláusulas
/contracts/templates         Modelos de Contrato
/contracts/templates/new     Novo modelo
/contracts/templates/:id     Detalhe/edição do modelo
/contracts/:id               Detalhe do contrato
/contracts/:id/edit          Editor do contrato
/contracts/:id/pdf           Pré-visualização do PDF
```

## Testes e verificação

| Verificação | Resultado |
|-------------|-----------|
| `flutter analyze` | **0 erros**; 6 warnings + 117 infos (todas pré-existentes — nenhuma introduzida pela fase MASTER) |
| `flutter test test/features/contracts/` | **197 testes passando** |
| `flutter test` (suíte completa) | **4010 testes passando** |
| `flutter build macos --release` | ✅ Build concluído (71.5 MB) |

## Validação visual no Mac

- PDF Premium de 4 páginas com 16 cláusulas numeradas sequencialmente (PRIMEIRA → DÉCIMA SEXTA), tabela de serviços, disposições finais, observações, assinaturas e QR de validação.
- Composição da página 4 aprovada pelo PO: **Disposições finais → Observações → Assinaturas → Validação do documento → QR Code**.
- Evidências locais (não versionadas): `.tmp_ref/evp_master_contrato_4paginas.pdf` e `.tmp_ref/evp_master_contrato_p{1..4}.png`.

## Lições aprendidas

1. **Contrato = fonte única de verdade** — após a criação, cláusulas, observações e status do contrato dirigem o PDF; nunca consultar a biblioteca na geração.
2. **Cópia, nunca vínculo** — `sourceLibraryId` rastreia a origem, mas o texto é sempre duplicado e independente; alterar Biblioteca/Modelo não altera contratos existentes.
3. **Resolver como fonte única de recomendação** — modelo explícito → modelo ativo da categoria → fallback da biblioteca; sem regra espalhada.
4. **Numeração dinâmica** — sem cláusula fixa; ordinais derivados da posição real (`_clauseOrdinal`), respeitando reordenações.
5. **Pré-visualização = mesmo documento** — um único `ContractPdfGeneratorService` para preview e final; nenhum conteúdo paralelo.
6. **PDF honesto** — sem fallback de cláusulas demo; se `ContractClauses` estiver vazio, o PDF/estado orienta a adicionar as cláusulas recomendadas.
7. **EditPolicy na máquina de estados** — ENVIADO não é editável (conteúdo já enviado); ASSINADO é congelado.
8. **Migrations estritas para colunas** — `from == N` quando `createTable` atual já inclui as colunas, evitando "duplicate column" em saltos.

## Fora de escopo (mantido)

- Assinatura digital / provedores externos de assinatura.
- Envio automático por e-mail/WhatsApp.
- Auditoria de eventos de assinatura / notificações.
- Persistência de `ContractSignatureStatus` como coluna do contrato.
- Edição manual do arquivo PDF (Contrato = documento editável; PDF = representação gerada).
- QR Code de validação **não** é assinatura digital — apenas código de verificação do documento.

## Critérios de aceite (fase MASTER)

- [x] Detalhe e PDF mostram o MESMO conjunto de cláusulas (fonte única).
- [x] Novos contratos recebem cópias das cláusulas aplicáveis (modelo → categoria → biblioteca).
- [x] Contratos antigos sem cláusulas podem ser corrigidos via "Adicionar cláusulas recomendadas".
- [x] Cláusulas do contrato são editáveis/reordenáveis/removíveis, independentes da Biblioteca/Modelo.
- [x] Modelos têm cláusulas editáveis (composição/ordem/obrigatoriedade).
- [x] Alterações na Biblioteca/Modelo NÃO alteram contratos existentes.
- [x] Pré-visualização e geração final usam o mesmo documento real; regeneração substitui o PDF anterior.
- [x] Sem editor de PDF e sem redundância de "Editar contrato".
- [x] Estado ASSINADO congela edição e regeneração.
- [x] Numeração dinâmica: uma única CLÁUSULA PRIMEIRA…DÉCIMA SEXTA; reordenação acompanha posição real.
- [x] PDF Premium de 4 páginas aprovado pelo PO (status fechado).
- [x] Visual Premium preservado (grafite, dourado discreto, Playfair/Inter, respiro editorial).
