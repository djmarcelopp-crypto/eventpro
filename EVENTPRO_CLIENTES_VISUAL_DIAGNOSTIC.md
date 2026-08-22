# EVENTPRO — DIAGNÓSTICO VISUAL DE CLIENTES

Relatório de diagnóstico — **FASE 1 · CLIENTES** (somente análise, sem implementação).

---

## 1. Referência utilizada

- Arquivo: `EVENTPRO_MASTER_VISUAL_REFERENCE/02_CLIENTES.png.png`
- Observação: o caminho informado (`.../imagens/02_CLIENTES.png`) não existe; a imagem foi localizada em `EVENTPRO_MASTER_VISUAL_REFERENCE/` com extensão dupla `.png.png` (1536×864 px).
- Autoridade visual: **imagem de referência aprovada pelo PO**.

## 2. Estado atual da implementação

A tela de Clientes atualmente implementada (`lib/features/clients/clients_screen.dart`) é uma **lista simples**, com:

- `AppPageHeader` com título **"Clientes"** e apenas um **ícone "+"** (`Icons.add`) como ação (sem texto).
- Se não há clientes: `ClientsEmptyState` ("Nenhum cliente cadastrado").
- Se há clientes: `ListView.separated` (padding 24, espaçamento 16) centralizada com `maxWidth 720`, renderizando `ClientListItem` (um `AppCard` por cliente).
- O `ClientListItem` exibe: nome (ou nome fantasia), rótulo do tipo (Pessoa Física/Jurídica) em dourado, nome fantasia quando existe, contato primário (WhatsApp/telefone/e-mail) e documento formatado (CPF/CNPJ).
- Estado real observado no app em execução: **1 cliente** (demo "Ana Souza", Pessoa Física, WhatsApp +55 (67) 99999-0001), vindo do `demo_seeder.dart` (`demo-client-1`). Banco de dados: 1 registro.

Não existe qualquer busca, filtro, ordenação, contador, seções, avatar/iniciais, paginação ou bloco de aniversariantes no módulo Clientes.

---

## 3. Diferenças encontradas

### A) DIFERENÇAS VISUAIS

| # | Elemento (referência) | Estado atual |
|---|---|---|
| A1 | Título **com contador** (ex.: "Clientes (N)") | Título sem contador — apenas "Clientes" |
| A2 | Botão **"+ Novo cliente"** com rótulo de texto e ícone | Apenas **ícone "+"** no AppBar (sem rótulo) |
| A3 | **Campo de busca** com ícone de lupa | **Inexistente** |
| A4 | **Filtros** Todos / Pessoa Física / Pessoa Jurídica (chips/abas) | **Inexistentes** |
| A5 | **Ordenação** (dropdown/controle) | **Inexistente** |
| A6 | Bloco **"ÚLTIMOS CADASTRADOS"** com cards agrupados | **Inexistente** — lista única sem agrupamento |
| A7 | Bloco **"ANIVERSARIANTES DO MÊS"** | **Inexistente** |
| A8 | **Divisão/separador** entre as áreas (recência → aniversários → todos) | **Inexistente** — sem separações |
| A9 | Seção **"TODOS OS CLIENTES"** com cabeçalho próprio | **Inexistente** — lista sem cabeçalho de seção |
| A10 | **Avatar/iniciais** do cliente nos cards | **Inexistente** — cards sem avatar, só texto |
| A11 | **Paginação** (controles no rodapé) | **Inexistente** — lista completa sem paginação |
| A12 | **Quantidade de clientes** exibida na tela | **Não exibida** |
| A13 | Hierarquia/layout: header de busca/filtros + blocos de conteúdo | Lista única simples, sem hierarquia por blocos |
| A14 | Navegação lateral (rail) presente na captura da referência | Depende do AppShell (largura da janela); **fora do escopo** deste módulo |

### B) DIFERENÇAS FUNCIONAIS

| # | Funcionalidade (referência) | Estado atual |
|---|---|---|
| B1 | Buscar clientes por nome/contato/documento | **Não implementada** |
| B2 | Filtrar por tipo (PF/PJ) | **Não implementado** |
| B3 | Ordenar a lista | **Não implementado** |
| B4 | Paginar a lista | **Não implementado** |
| B5 | Bloco "ÚLTIMOS CADASTRADOS" derivado da data de criação | **Não implementado** |
| B6 | Bloco "ANIVERSARIANTES DO MÊS" derivado de `birthday` | **Não implementado** (o campo `birthday` já existe no modelo e é cadastrado no formulário, mas não é usado na listagem) |
| B7 | Ações de novo cliente / detalhe | **Já funcionam** (push para `clientsNew` e `clientsDetail`) |

### C) DIFERENÇAS DE DADOS/CONTEÚDO

| # | Item | Estado atual |
|---|---|---|
| C1 | Quantidade de clientes exibida | 1 cliente demo (seeder) — sem contador na tela |
| C2 | Dados de demonstração | Seeder cria 1 cliente (`demo-client-1`); a referência mostra vários clientes com contato/documento variados |
| C3 | Aniversariantes | Nenhum dado de aniversário no seeder atual; campo `birthday` existente mas não povoado nos dados demo |
| C4 | Informações por cliente no card | Atual: nome/fantasia + tipo + contato + documento. Referência: avatar/iniciais + nome + tipo + contato (+ demais campos) |

### D) ELEMENTOS QUE JÁ ESTÃO CORRETOS

1. **Tema dark com acento dourado/gold**: o rótulo do tipo (Pessoa Física/Jurídica) usa `AppColors.primary` (`#D4AF37`), coerente com a identidade.
2. **Tipografia base**: título "Clientes" via `AppPageHeader` (headlineMedium) e textos de card com `titleSmall`/`bodyMedium`/`caption` — em linha com o Design System.
3. **Estrutura de card**: `AppCard` (superfície `#1E1E1E`, borda `#2A2A2A`, raio 20) — consistente com os demais módulos.
4. **Formatação de dados**: CPF/CNPJ com máscaras e contato primário (WhatsApp → telefone → e-mail) corretos.
5. **Fluxo de navegação**: botão de novo cliente (push) e abertura de detalhe funcionam.
6. **Empty state**: `ClientsEmptyState` com ícone, mensagem e ação "Novo cliente" — adequado.
7. **Modelo de dados**: `Client` já possui `birthday`, `createdAt`, `tradeName`, `whatsApp`, `phone`, `email`, `document` — base suficiente para os blocos da referência.

### E) POSSÍVEIS RISCOS DE ALTERAÇÃO (caso haja autorização futura)

1. **Regressão em testes existentes**: `test/widget_test.dart` navega até a tela usando `find.text('Clientes')` e `find.text('Novo cliente')`; adicionar contador no título ou substituir o botão por texto pode quebrar esses finders. Requer atualização controlada dos testes.
2. **Derivados de estado**: busca/filtro/ordenação/paginação exigirão derivados sobre `clientsProvider` (ex.: `clientSearchQueryProvider`, `clientFilterProvider`) — mudança de escopo no provider, sem alterar repositório/banco.
3. **Bloco aniversariantes**: depende de `birthday` populado; dados demo atuais não o possuem (precisaria povoar sem tocar no schema).
4. **Avatar/iniciais**: novo elemento visual com regras de token/cor — deve seguir o Design Freeze (não inventar).
5. **Layout responsivo**: a referência assume largura com rail; em janela estreita o comportamento deve manter o modo drawer atual do AppShell (fora do escopo).
6. **Não duplicar infraestrutura**: reutilizar `AppCard`, `AppPageHeader`, tokens existentes; não criar "segundo" padrão de card.

---

## 4. Arquivos que provavelmente precisarão ser alterados (se autorizado)

- `lib/features/clients/clients_screen.dart` — estrutura da tela (busca, filtros, seções, contador, paginação).
- `lib/features/clients/widgets/client_list_item.dart` — card com avatar/iniciais e informações adicionais.
- `lib/features/clients/providers/clients_provider.dart` — derivados de busca/filtro/ordenação (sem tocar em repositório/banco).
- Prováveis novos widgets: campo de busca, chips de filtro, seções "ÚLTIMOS CADASTRADOS" / "ANIVERSARIANTES DO MÊS", avatar com iniciais, paginação.
- `test/widget_test.dart` e testes de Clientes — atualização de finders/asserções se o título/contador/botão mudarem.

## 5. Arquivos que NÃO devem ser alterados

- Banco/schema (Drift), repositórios, mappers, serviços de busca CEP/CNPJ, validadores.
- `AppShell`, `app_shell_destination.dart`, navegação global.
- Agenda Pro, Centro de Operações, Catálogo, Orçamentos, Financeiro, Estoque, Equipe, Logística, Contratos e PDFs.
- Identidade/branding global, `AppColors`, `AppTextStyles`, `AppCard` (tokens mestres).
- `demo_seeder.dart` (salvo autorização específica para dados de demonstração).

---

## 6. Conclusão

A implementação atual de Clientes é uma **lista funcional mínima**, **muito distante** da referência visual oficial. As diferenças são majoritariamente de **estrutura e layout** (A1–A13) e **funcionalidade de listagem** (busca/filtro/ordenação/paginação/seções), com **nenhum** dos blocos premium da referência presente.

Não houve alteração de código, banco, providers, repositórios, navegação ou qualquer outro módulo.

**DIAGNÓSTICO ENTREGUE. PARADO — aguardando autorização explícita do Product Owner para implementar.**
