# Missão final — Agenda OPPER PRO: correções + homologação

**Data:** 21/10/2026
**Branch:** `recovery/eventpro-congelado-aprovado`
**Escopo:** correções visuais/funcionais da Agenda Inteligente em Preto e Dourado,
sem migração no banco oficial, sem commit e sem build de distribuição.

---

## 1. Causa-raiz encontrada na aba SEMANA

A aba não estava “sem dados”: ela **quebrava o layout**. A implementação antiga
envolvia cada linha da grade em `IntrinsicHeight` e, dentro das colunas, o
`AgendaOccupancyListItem` usa `LayoutBuilder`. O Flutter não calcula dimensões
intrínsecas de um `LayoutBuilder`, então o `performLayout` lançava exceção e a
árvore de renderização não era concluída — a aba aparecia vazia.

A nova implementação não usa `IntrinsicHeight`. A grade foi reconstruída como
quadro semanal real, com altura derivada do corpo da tela e rolagem por coluna
quando há mais compromissos do que cabe.

---

## 2. Implementações realizadas

### 2.1 Identidade visual (OPPERAI → OPPER PRO)

- O asset `assets/branding/opper_pro/opper_pro_wordmark.png` era, na verdade, o
  **logo antigo “OPPERAI”**. Foi substituído pelo lockup oficial OPPER PRO
  extraído do master `EVENTPRO_MASTER_VISUAL_REFERENCE/01_OPPER_PRO_LOGO_MASTER.png.png`
  (fundo removido, RGBA):
  - `opper_pro_wordmark.png` — “OPPER PRO” (sem a assinatura);
  - `opper_pro_lockup.png` — wordmark + fio + “INTELIGÊNCIA PARA EVENTOS”;
  - `opper_pro_emblem.png` — monograma oficial “OP” do master de ícone.
- `macos/Runner/Info.plist` e `ios/Runner/Info.plist`: `CFBundleName` e
  `CFBundleDisplayName` passaram de `OPPERAI` para `OPPER PRO`; textos de
  permissão (microfone, fala, fotos) atualizados.
- Os assets antigos foram preservados em
  `.backups_eventpro/agenda_final_20261021/branding_anterior/`.
- Nenhum slogan, ícone ou símbolo foi inventado.

### 2.2 Botão de perfil

- O avatar era um `Container` decorativo: sem ação quando não havia iniciais e
  com boneco (`person_outline`) quando o perfil não estava carregado.
- Agora é um **botão real** (`agenda_operator_profile_button`) com
  `Tooltip`/`Semantics`, que abre a funcionalidade de perfil JÁ existente:
  `AppRoutes.settingsCompany` (tela de perfil da empresa, com voltar).
- As iniciais vêm do MESMO dado do módulo Configurações
  (`companyProfileProvider.tradeName`), através do utilitário
  `operatorInitialsFromTradeName`:
  `MARCELO PP FESTAS & EVENTOS` → **MP** (como na referência).
- Sem perfil carregado, o círculo é neutro (engrenagem) e continua clicável;
  o boneco decorativo foi removido.

### 2.3 Visão SEMANA (prioridade)

- Sete dias **Domingo → Sábado**, com a semana do dia em foco.
- Eventos reais distribuídos por data/horário; mesma coleção filtrada da Agenda
  (OPERAÇÃO x LIFE) e mesma regra de sobreposição da folha do dia.
- Compromissos que viram a meia-noite aparecem nos **dois dias**, com o horário
  recortado (`22:00–24:00` e `00:00–02:00`) — nada de cópia fictícia.
- Navegação por setas entre semanas + botão “Hoje”; o dia da semana em foco é
  preservado.
- Clique no evento seleciona o dia e abre o **detalhe existente**; clique no
  cabeçalho do dia leva à folha do dia naquela data.
- Semana sem eventos mostra faixa declarada “Nenhum compromisso nesta semana.”,
  mantendo os sete dias visíveis.
- A grade preenche a altura do corpo; cada coluna rola internamente quando
  necessário.

### 2.4 Visão MÊS

- Navegação por mês (◀/▶) e “Hoje”, usando `changeMonth`/`selectToday` do
  estado central único.
- A grade cresce para ocupar a altura disponível (células maiores, sem faixa
  solta no topo), mantendo o teto para não virar células gigantes.

### 2.5 Visão LISTA

- **Correção de dados:** a vista recebia o mês visível, mas agrupava a coleção
  INTEIRA (mostrava compromissos de outros meses). Agora filtra pelo mês
  visível com a mesma regra de sobreposição.
- Navegação por mês + “Hoje”, contador de compromissos e estado vazio do mês.

### 2.6 Cartão de evento

- Na folha do dia, o cartão passou a ter o contorno quente e fino da referência
  (ouro a 22%), em vez do hairline cinza dos módulos. O card compacto da semana
  segue a mesma linguagem (filete dourado, título branco, hora dourada).

### 2.7 Clima

- Não existe fonte de previsão configurada no projeto (nenhuma chave/serviço de
  clima). A porta `agendaWeatherPortProvider` continua sem implementação e o
  cartão mantém o estado **honesto**: `--°` + “Clima indisponível” +
  “Nenhuma fonte de previsão configurada.” Nenhum número é inventado.
- Foi adicionado teste garantindo que nenhuma temperatura fictícia aparece.

---

## 3. Arquivos alterados

### Código
- `lib/features/agenda/agenda_screen.dart`
- `lib/features/agenda/providers/agendapro_view_state_provider.dart`
- `lib/features/agenda/widgets/agenda_top_bar.dart`
- `lib/features/agenda/widgets/agenda_week_view.dart`
- `lib/features/agenda/widgets/agenda_month_view.dart`
- `lib/features/agenda/widgets/agenda_list_view.dart`
- `lib/features/agenda/widgets/agenda_occupancy_list_item.dart`
- `lib/features/agenda/utils/agenda_operator_initials.dart` (novo)

### Marca / plataforma
- `assets/branding/opper_pro/opper_pro_wordmark.png`
- `assets/branding/opper_pro/opper_pro_lockup.png`
- `assets/branding/opper_pro/opper_pro_emblem.png`
- `macos/Runner/Info.plist`
- `ios/Runner/Info.plist`

### Testes
- `test/features/agenda/agenda_test_helpers.dart` (rotas de perfil no harness)
- `test/features/agenda/agenda_week_view_test.dart` (novo)
- `test/features/agenda/agenda_modes_navigation_test.dart` (novo)
- `test/features/agenda/zz_agenda_evidence_export_test.dart` (export de evidência)

---

## 4. Testes e resultados

| Verificação | Resultado |
|---|---|
| `flutter analyze` | **186 avisos/infos, TODOS pré-existentes** fora da Agenda; **0 issues** nos arquivos alterados pela missão |
| `flutter test test/features/agenda` | **312 aprovados, 0 falhas** (suíte final) |
| Suíte completa `flutter test` | **6.737 aprovados, 26 skip, 2 falhas pré-existentes** (`quote_identity_real_database_test.dart`) |
| Golden de conformidade da tela inteira | **2,52%** de divergência (limite 6%) — antes era 0,00% porque o golden continha o logo OPPERAI; a diferença residual é a marca oficial + rasterização |
| `flutter build macos --debug` (script de homologação) | **sucesso** |

Observação de flakiness: numa execução intermediária da pasta `test/features/agenda`,
`new_agenda_block_screen_test.dart` falhou por timing sob carga paralela. O mesmo
teste passou isolado (9/9), na suíte completa e na reexecução final da pasta
(312/312) — não é regressão da Agenda.


Cobertura nova:
- sete dias Dom→Sáb e ausência do oitavo dia;
- evento no dia/horário correto e ordem cronológica;
- virada de meia-noite nos dois dias com horário recortado;
- setas de semana, “Hoje”, semana sem eventos;
- clique no evento abre o detalhe; clique no dia abre a folha do dia;
- perfil: iniciais reais (MP), ausência do boneco, navegação e retorno;
- Mês e Lista: navegação, filtro do mês, estado vazio;
- clima indisponível sem números inventados.

---

## 5. Evidências visuais

`docs/evidence/agenda-final-20261021/`

| Arquivo | Conteúdo |
|---|---|
| `01_dia_1584.png` | modo Dia, 1584×993, marca oficial + perfil MP |
| `02_semana_1584.png` | modo Semana com evento real do banco (21/10 18:00–20:00) |
| `03_mes_1584.png` | modo Mês preenchendo a área |
| `04_lista_1584.png` | modo Lista do mês visível |
| `05_semana_vazia_1584.png` | semana sem eventos com estado vazio declarado |
| `06_dia_1280.png` … `09_lista_1280.png` | os quatro modos em 1280×800 |

Os renders usam os MESMOS dados de bloco do banco oficial em outubro/2026
(21/10, 29/10 e 30/10), em harness isolado. O golden `p022_goldens` continua
guardando a tela contra regressões.

**Bloqueio de captura do app real:** a sessão macOS continua bloqueada
(`CGSSessionScreenIsLocked = Yes` em 21/10 17:5x), e o `screencapture` devolve
tela preta. O app foi recompilado (build de 17:49, posterior a todas as
alterações de código) e está aberto no novo build (processo ativo lendo o banco
de homologação), mas a captura da janela real exige desbloquear a sessão. Nenhum
resultado foi maquiado: as evidências acima são renders determinísticos do
harness, e a validação visual final deve ser feita ao desbloquear.

---

## 6. Situação das quatro visões

| Visão | Situação |
|---|---|
| **Dia** | Funcional; folha do dia, calendário, clima, próximos eventos; cartão com contorno da referência |
| **Semana** | **Corrigida** (bug de layout resolvido); 7 dias, eventos reais, navegação, detalhe, estado vazio |
| **Mês** | Funcional; navegação por mês + Hoje; grade preenche a área |
| **Lista** | Funcional; filtro corrigido para o mês visível; navegação + vazio |

**Perfil:** botão real com iniciais do perfil da empresa, abre
`/settings/company` e volta para a Agenda.
**Clima:** fonte inexistente → indisponível honesto (sem números inventados).

---

## 7. Estado final

### Banco de dados (revalidado às 17:5x)
- Oficial: `user_version = 36`, `agenda_blocks = 17`, **sem coluna `kind`**
  (`id, title, notes, start, end, created_at, updated_at, scope`).
- SHA-256 do oficial: `7306b6dec85947d8ab30c3b69700f31e26e02acc3858f29a35dcb509a533203a`
  (mesmo hash do início da missão).
- `mtime` do arquivo oficial: **21/10 13:38** — inalterado; a revalidação foi
  feita com `sqlite3` em modo `ro`.
- Nenhuma migração/escrita/reset no banco oficial. O app em execução abriu
  apenas `com.example.eventpro.agendahml` (confirmado por `lsof`).
- O banco de homologação está em `user_version = 37` (migração permitida no
  container cópia).

### Git
- Trabalho local, **sem commit, sem push, sem build de distribuição**.
- `macos/Runner/Configs/AppInfo.xcconfig` restaurado por hash pelo script
  (`sha256 0d177e90...`).

### Processos
- Novo build aberto: `build/macos/Build/Products/Debug/Opper Pro Agenda.app`,
  PID ativo, usando o banco cópia de homologação.
- O processo antigo (logo OPPERAI) foi encerrado para carregar o build novo;
  nenhum outro processo válido foi tocado.

### Pendências reais
1. Desbloquear o Mac e fazer a conferência visual final na janela real
   (capturas impossíveis com a sessão bloqueada).
2. Revisão do Marcelo sobre o novo tamanho da marca na faixa (o logo oficial é
   mais largo que o antigo; a barra foi mantida sem overflow em 1280 e 1584).
3. As 2 falhas pré-existentes de `quote_identity_real_database_test.dart`
   continuam fora do escopo (não foram introduzidas por esta missão).

---

## 8. Como abrir o aplicativo

Com o Mac desbloqueado:

```bash
cd /Users/marcelodj/eventpro
bash scripts/run_agenda_visual_homolog.sh
```

O script:
- compila em debug;
- usa `PRODUCT_NAME = Opper Pro Agenda` e
  `PRODUCT_BUNDLE_IDENTIFIER = com.example.eventpro.agendahml`;
- abre uma CÓPIA do banco no container de homologação;
- restaura o `AppInfo.xcconfig` por hash ao terminar.

O build já está pronto; para abrir sem recompilar:

```bash
open "/Users/marcelodj/eventpro/build/macos/Build/Products/Debug/Opper Pro Agenda.app"
```
