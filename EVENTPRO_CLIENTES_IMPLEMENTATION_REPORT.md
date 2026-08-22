# EVENTPRO — FASE 1 · IMPLEMENTAÇÃO DE CLIENTES

Relatório de implementação da tela **Clientes** do EventPro ERP, aprovada pelo Product Owner (PO) com base na referência visual oficial.

---

## 1. Referência visual utilizada

| Item | Valor |
|---|---|
| Referência oficial | `EVENTPRO_MASTER_VISUAL_REFERENCE/02_CLIENTES.png.png` |
| Status da referência | Aprovada pelo PO (autoridade visual exclusiva) |
| Reinterpretação / redesenho | Não aplicado — nenhum |

Nenhuma nova referência foi criada, nenhum design foi reinterpretado e nenhuma imagem foi substituída.

---

## 2. Escopo implementado (10 itens)

| # | Requisito | Implementação |
|---|---|---|
| 1 | Cabeçalho | `ClientsPageHeader` com eyebrow **"CADASTRO"**, título **"CLIENTES • N"** (N = quantidade real de clientes no banco) e botão **"+ Novo cliente"** |
| 2 | Busca | `ClientSearchField` por **nome, CPF/CNPJ, e-mail e telefone**, com normalização de acentos/caixa e correspondência por dígitos (doc/telefone); atalho visual **⌘K** exibido enquanto vazio (foco via ⌘K) |
| 3 | Filtros | `ClientTypeFilterBar`: **Todos / Pessoa Física / Pessoa Jurídica** |
| 4 | Ordenação | `ClientSortSelector`: **por Nome** (case-insensitive), coerente com a referência |
| 5 | Seção "ÚLTIMOS CADASTRADOS" | Lista dos 3 clientes mais recentes por **`createdAt`** real |
| 6 | Seção "ANIVERSARIANTES DO MÊS" | Lista por **`birthday`** real, ordenada por dia do mês; ocultada quando não há aniversariantes; **nenhum dado artificial** |
| 7 | Seção "TODOS OS CLIENTES" | Lista paginada com contador; quando sem filtro, exclui os clientes já exibidos nos destaques (evita duplicidade) |
| 8 | Lista | `ClientListItem`: **avatar circular com iniciais**, nome (nome fantasia como título quando PJ), **PF/PJ**, **cidade/UF** quando disponível, **telefone/WhatsApp** quando disponível e navegação para o detalhe do cliente |
| 9 | Paginação | `ClientsPaginationBar`: 8 itens por página sobre os **dados reais** do banco |
| 10 | Contador | Quantidade **real** de clientes no banco (via `clientsProvider`, alimentado pelo repositório) |

---

## 3. Arquivos alterados

### 3.1 Modificados (somente módulo Clientes)

| Arquivo | Alteração |
|---|---|
| `lib/features/clients/clients_screen.dart` | Tela reescrita com o layout da referência (header, busca, filtros, ordenação, seções, paginação, estado vazio e sem resultados) |
| `lib/features/clients/widgets/client_list_item.dart` | Item de lista com avatar de iniciais, nome fantasia/razão social, PF/PJ, cidade/UF e telefone |
| `test/widget_test.dart` | Asserções ajustadas ao novo header ("CLIENTES • N") e ao novo conteúdo do item de lista |

### 3.2 Novos (módulo Clientes)

**Widgets:**
- `lib/features/clients/widgets/clients_page_header.dart`
- `lib/features/clients/widgets/client_search_field.dart`
- `lib/features/clients/widgets/client_type_filter_bar.dart`
- `lib/features/clients/widgets/client_sort_selector.dart`
- `lib/features/clients/widgets/client_section_header.dart`
- `lib/features/clients/widgets/client_avatar.dart`
- `lib/features/clients/widgets/clients_pagination_bar.dart`

**Estado / lógica (pure functions testáveis):**
- `lib/features/clients/providers/client_list_controller.dart` — estado de UI (busca/filtro/ordenação/página), filtragem, ordenação, destaques (recentes/aniversariantes) e `computeClientListView` (um único passe sobre os dados reais, sem providers derivados encadeados que causavam "setState during build")

**Utilitários:**
- `lib/features/clients/utils/client_search_matcher.dart`
- `lib/features/clients/utils/client_initials_extractor.dart`
- `lib/features/clients/utils/client_city_state_formatter.dart`

**Testes novos:**
- `test/features/clients/clients_list_screen_test.dart` (widget tests da tela)
- `test/features/clients/providers/client_list_controller_test.dart` (unit tests da lógica)

**Relatório de diagnóstico (fase anterior):**
- `EVENTPRO_CLIENTES_VISUAL_DIAGNOSTIC.md`

### 3.3 Fora do escopo — pré-existentes no working tree (não desta task)

Estes arquivos já estavam modificados antes do início desta Fase 1 (originários do **AJUSTE CIRÚRGICO DA AGENDA** e de geração automática de build) e **não foram tocados** por esta implementação:

- `lib/features/agenda/providers/agendapro_view_state_provider.dart`
- `test/features/agenda/agenda_test_helpers.dart`
- `macos/Flutter/GeneratedPluginRegistrant.swift`
- `windows/flutter/generated_plugin_registrant.cc`
- `windows/flutter/generated_plugins.cmake`
- `macos/**/Package.resolved`

---

## 4. Decisões técnicas relevantes

- **Dados reais:** a tela usa exclusivamente os dados persistidos no banco via `clientsProvider` (repositório). **Nenhum cliente fictício** foi criado e **nenhum aniversário artificial** foi inventado para "preencher" as seções.
- **Sem alteração de schema:** nenhum arquivo de Drift/database foi modificado. O modelo `Client` já possuía `createdAt` e `birthday` — suficientes para todos os requisitos.
- **Sem componentes compartilhados alterados:** `AppCard`, `AppTextStyles`, `AppColors` e demais compartilhados foram **reutilizados**, não modificados.
- **Estrutura de estado:** toda a derivação (filtros, ordenação, destaques, paginação) foi consolidada em `computeClientListView`, resolvendo o erro "setState or markNeedsBuild() called during build" que ocorria com providers derivados encadeados.

---

## 5. Verificações

### 5.1 `flutter analyze`

- **Erros:** 0
- **Issues totais:** 112 (todas `info`/warnings pré-existentes; nenhuma nova introduzida nesta fase)

### 5.2 Testes

| Suíte | Resultado |
|---|---|
| `flutter test test/features/clients/` | ✅ **134/134 passaram** |
| `flutter test test/widget_test.dart` | ✅ **56/56 passaram** |
| Suíte completa (`flutter test`) | ✅ **3813 passaram · 14 falharam** |

As **14 falhas** da suíte completa são **pré-existentes** e pertencem aos testes de **migração de banco** (ex.: `contract_migration_test`, `equipment_migration_test`, `financial_entry_quote_link_migration_test`). Verificação objetiva: um worktree temporário no `HEAD` da base congelada (`dc053c6`) foi criado e a suíte completa executada no baseline — resultado **3791 passaram · 14 falharam**, com **o mesmo conjunto exato de 14 falhas**. Comparação `comm` entre os dois conjuntos: **nenhuma falha nova** (zero regressões) e **nenhuma corrigida** por acaso.

### 5.3 `flutter build macos --debug`

- ✅ **SUCESSO**
- Artefato: `build/macos/Build/Products/Debug/eventpro.app`

### 5.4 Abertura do app

- A nova build foi aberta, mas o macOS manteve em execução uma **instância anterior** (iniciada às 21:15, antes do rebuild das 23:22) exibindo a tela antiga. O encerramento dessa instância foi bloqueado/cancelado a pedido do fluxo de aprovação.
- **Para a validação visual do PO:** encerrar a instância atual do EventPro (⌘Q no app ou Menu > Sair) e abrir novamente `build/macos/Build/Products/Debug/eventpro.app` — a tela **Clientes** exibirá a nova implementação.

---

## 6. Regressões verificadas (antes de finalizar)

| Verificação | Resultado |
|---|---|
| Agenda Pro inalterada | ✅ Intacta (o diff do `agendapro_view_state_provider.dart` é o fix pré-existente de data, de task anterior) |
| Navegação global (AppShell / GoRouter / ícones) | ✅ Intacta |
| Centro de Operações / Catálogo / Orçamentos / Financeiro / Estoque / Equipe / Logística / Contratos / PDFs | ✅ Intocados |
| Banco / schema | ✅ Nenhuma alteração |
| Branding global / tema | ✅ Intocados |
| `test/features/agenda` | ✅ Inalterado por esta fase |

---

## 7. Próximo passo

Aguardar a **validação visual do PO** da tela **Clientes**.

**Não iniciar:** Catálogo · Orçamentos · Financeiro · Contratos.

CLIENTES É A ÚNICA FASE AUTORIZADA NESTE MOMENTO.
