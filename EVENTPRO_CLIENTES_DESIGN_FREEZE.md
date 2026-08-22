# EVENTPRO — FASE 1 · CLIENTES · DESIGN FREEZE

**Data:** 2026-08-15
**Status:** ✅ **APROVADO E CONGELADO PELO PO**

---

## 1. Registro de aprovação

O Product Owner **aprovou** a tela **CLIENTES** após validação visual da build Release.

A partir deste momento, **CLIENTES é uma tela praticamente congelada**:

- Nenhuma alteração é permitida sem nova **autorização explícita do PO**.
- Isso inclui (mas não se limita a): layout; divisão **ÚLTIMOS CADASTRADOS / ANIVERSARIANTES DO MÊS**; lógica de aniversários; filtros; busca; ordenação; paginação; cabeçalho; estilos; espaçamentos; tipografia; cores; cards; TODOS OS CLIENTES; contador; botão "+ Novo cliente".

---

## 2. Estado congelado (fonte de verdade)

### 2.1 Referência visual

| Item | Valor |
|---|---|
| Referência oficial | `EVENTPRO_MASTER_VISUAL_REFERENCE/02_CLIENTES.png.png` |
| Status | **FECHADO / APROVADO** |

### 2.2 Composição congelada

1. **Cabeçalho:** eyebrow `CADASTRO`, título `CLIENTES • N`, `EVENTPRO` no canto superior direito, botão `+ Novo cliente`.
2. **Busca** em largura ampla — placeholder completo: *"Buscar por nome, CPF/CNPJ, e-mail ou telefone..."*.
3. **Filtros:** `Todos` (padrão) / `Pessoa Física` / `Pessoa Jurídica`.
4. **Ordenação** à direita (por nome).
5. **Divisão visual no topo (lado a lado):**
   - **ESQUERDA:** `ÚLTIMOS CADASTRADOS`
   - **DIREITA:** `ANIVERSARIANTES DO MÊS` (sempre presente, mesmo vazio)
6. **`TODOS OS CLIENTES`** abaixo, ocupando a largura principal — avatar/iniciais, `nome → tipo → cidade → telefone → ação`, paginação e contador.
7. **Aparência premium** dark + gold.

### 2.3 Lógica de aniversário congelada

- Comparação **somente DIA + MÊS**; **o ano de nascimento é ignorado**.
- `15/08/2000` é aniversário em `15/08/2026`, `15/08/2027`, etc.
- Aniversário exatamente hoje → badge **"Hoje"** no item de `ANIVERSARIANTES DO MÊS`.
- Um cliente cadastrado recentemente E aniversariante do mês aparece **nos dois painéis** (são informações distintas).
- O badge "Hoje" de `ÚLTIMOS CADASTRADOS` (cadastro de hoje/ontem) **não se confunde** com o badge de aniversário.

---

## 3. Arquivos do estado congelado (módulo Clientes)

| Arquivo | Papel |
|---|---|
| `lib/features/clients/clients_screen.dart` | Tela principal |
| `lib/features/clients/providers/client_list_controller.dart` | Estado/lógica (filtros, ordenação, destaques, paginação, `isBirthdayToday`) |
| `lib/features/clients/providers/clients_provider.dart` | Provider dos clientes |
| `lib/features/clients/widgets/*` | Header, busca, filtros, ordenação, seções, avatar, item, paginação |
| `lib/features/clients/utils/*` | Search matcher, iniciais, cidade/UF, contador |
| `test/features/clients/*` | Testes unitários + widget da tela |

---

## 4. Verificações do estado congelado

| Verificação | Resultado |
|---|---|
| `flutter analyze` | ✅ Sem issues nos arquivos de Clientes |
| Testes da feature Clientes | ✅ **146 passando** |
| `flutter test test/widget_test.dart` | ✅ **56 passando** |
| `flutter build macos` | ✅ Release construído |

---

## 5. Regra de alteração futura

> **Qualquer alteração em CLIENTES somente poderá ocorrer mediante nova autorização explícita do PO.**

Sem essa autorização, o módulo deve permanecer **intocado** (código, layout, lógica, testes, documentação).

---

*Fim do registro de design freeze da FASE 1 — CLIENTES.*
