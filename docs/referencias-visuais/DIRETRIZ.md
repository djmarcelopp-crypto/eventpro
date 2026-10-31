# Diretriz visual ratificada — OPPER PRO

Registro da decisão do Product Owner de 25/10/2026 (22:36). Este arquivo
**substitui** a classificação anterior e passa a ser a autoridade única sobre
qual referência vale para qual plataforma.

Somente documentação: nenhum original foi renomeado, movido ou sobrescrito.

---

## 1. Autoridade por plataforma

| Plataforma | Referência oficial | Caminho | md5 | Situação |
|---|---|---|---|---|
| **iPhone / iOS** | `Painel Premium do Opper Pro.png` | `~/Desktop/Painel Premium do Opper Pro.png` | `65665bd1fcf6cae049fd7790bfad297b` | **MASTER MOBILE/TABLET** |
| **Android** | idem | idem | idem | **MASTER MOBILE/TABLET** |
| **iPad** | idem (adaptação responsiva) | idem | idem | **MASTER MOBILE/TABLET** |
| **Tablets Android** | idem (adaptação responsiva) | idem | idem | **MASTER MOBILE/TABLET** |
| **Mac** | ver pendência **P-02** | — | — | ⚠️ a definir |
| **Windows** | ver pendência **P-02** | — | — | ⚠️ a definir |

Escopo da prancha mobile, conforme a diretriz: **estrutura, identidade,
navegação, proporções, hierarquia, cores e estilo**. A adaptação por tamanho de
tela é responsiva; **não** se reorganizam módulos por preferência.

---

## 2. O que a prancha mobile realmente contém (medido)

Arquivo: 1536×1024, RGB, 1.829.556 bytes.

Composição: **5 telas de celular em retrato**, alinhadas em uma faixa horizontal.

| # | Bordas verticais (px) | Largura | Conteúdo observado |
|---|---|---|---|
| 1 | 21 → 307 | 286 | Abertura/login: marca OPPER PRO centralizada, campos de acesso, ação principal dourada |
| 2 | 325 → 610 | 285 | **Visão Geral mobile**: saudação, campo de busca, cartões de indicadores, faixa de agenda do dia, **barra de navegação inferior** |
| 3 | 626 → 918 | 292 | Tela de conteúdo em cartões empilhados (leitura: agenda/dia ou clientes) — **a confirmar (P-01)** |
| 4 | 931 → 1220 | 289 | Grade de cartões em 2 colunas com ícones (leitura: módulos/catálogo) — **a confirmar (P-01)** |
| 5 | 1235 → 1513 | 278 | Lista densa com valores e uma linha em destaque (leitura: orçamentos/financeiro) — **a confirmar (P-01)** |

Geometria de uma tela: ≈ **285 × 584 px** → proporção **0,488** (≈ 9:18,4),
compatível com celular moderno. Medido por detecção de bordas fortes
(`|∂I/∂x|`), não por estimativa visual.

### Barra de navegação inferior

Presente e persistente nas telas 2 a 5. **5 itens**, sendo 1 destino ativo
destacado com pílula/realce dourado. Há ícone + rótulo em cada item.

> Os rótulos não são transcrevíveis: o microtexto do render é sintético e não
> sobrevive à ampliação (testado até 9× com autocontraste e unsharp mask).
> Por isso os 5 destinos são **pendência P-01**, não invenção.

---

## 3. Correção de registro (erro anterior)

A classificação anterior descrevia `Painel Premium do Opper Pro.png` como
“painel desktop”. **Estava errado.** A análise estrutural mostra 5 telas de
celular em retrato. O bloqueio **C-01** (“prancha mobile ausente”) fica
**encerrado e retirado**, porque o Product Owner ratificou este arquivo como
master mobile/tablet.

Registrado aqui para que nenhum artefato futuro repita a classificação errada.

---

## 4. Referências da Mesa (inventário atual — 5 arquivos)

| Arquivo | Dimensão | md5 | Papel |
|---|---|---|---|
| `Painel Premium do Opper Pro.png` | 1536×1024 | `65665bd1…` | **MASTER MOBILE/TABLET** |
| `OPPERPRO_ Gestão de Eventos em Todos os Dispositivos.png` | 1536×1024 | `ae132d24…` | Única arte da Mesa com **janela desktop em paisagem** (menu lateral + barra superior + conteúdo) |
| `OPPER PRO_ Inteligência para Eventos.png` | 1536×1024 | `674cd0e3…` | Arte hero com telas em **retrato** — orientação mobile, não desktop |
| `Logo corporativo OPPER PRO em metal e ouro.png` | 2172×724 | `26562182…` | Marca — **aprovada em uso** |
| `OPPER_PRO_icone_oficial.png` | 1024×1024 | `2f3061a6…` | Ícone — **aprovada em uso** |

Os dois md5 de marca acima conferem byte a byte com os assets embarcados no app.

---

## 5. Pendências reais — exigem decisão antes de implementar

### P-01 · Destinos da barra inferior (5 itens) — ✅ RESOLVIDO em 25/10/2026

**Decisão (autonomia técnica autorizada pelo PO):**

| # | Destino | Rota | Justificativa |
|---|---|---|---|
| 1 | Visão Geral | `/dashboard` | É a própria tela 2 da prancha (home). |
| 2 | Agenda | `/agenda` | Núcleo operacional do dia — prioridade 3 da diretriz. |
| 3 | Orçamentos | `/quotes` | Espinha comercial: cliente → orçamento → contrato. |
| 4 | Financeiro | `/financial` | Dinheiro do evento (receitas e despesas). |
| 5 | DJ PRO AI | `/assistant` | Diferencial central do produto — prioridade 2. |

Regras da decisão:

- **Nenhum módulo novo.** Todas as cinco rotas já existiam no shell; nenhum
  atalho inventado.
- **A gaveta permanece** como índice completo (15 destinos). A barra é atalho
  primário, não uma segunda navegação.
- Rótulos e ícones vêm de `appShellDestinations` — barra e gaveta não podem
  divergir.
- **Retrato apenas.** A prancha master é composta de telas em retrato
  (proporção 0,488); a barra reproduz esse padrão. Em paisagem/janela baixa o
  shell mantém a gaveta.
- **Rotas empilhadas** (detalhe, formulário, PDF) não recebem barra: elas já
  têm rodapé de ações próprio.

Implementação: `lib/core/navigation/app_shell_bottom_bar.dart`.


### P-02 · MASTER MAC e MASTER WINDOWS não identificáveis ⛔ bloqueia Prioridade 4 em desktop

A diretriz cita “referências na Mesa destinadas ao desktop” e “duas referências
adicionais … sem substituir a referência principal correspondente”. Mas a Mesa
tem **apenas uma** arte com janela desktop em paisagem
(`OPPERPRO_ Gestão de Eventos em Todos os Dispositivos.png`). A outra
(`OPPER PRO_ Inteligência para Eventos.png`) é composta de telas em retrato.

Logo, não há como atribuir “principal”, “adicional Mac” e “adicional PC” com 1
arquivo. Preciso da atribuição explícita de cada arquivo a MAC e a WINDOWS.

### P-03 · Arquivo inventariado desapareceu da Mesa

`Painel OPPER PRO em Múltiplas Plataformas.png` (md5 `daca06ed9aa4…`) constava
do inventário gerado às 22:28. Às 22:32 a Mesa mudou (`~/.Trash` vazio) e o
arquivo **não está mais lá**. Confirmar se a remoção foi intencional; se sim, o
inventário passa de 41 para 40 itens.

### P-04 · Identidade das telas 3, 4 e 5

Ver seção 2. A estrutura é clara; o módulo exato de cada tela não é legível com
segurança. Confirmar o mapeamento antes de usar essas telas como gate visual.

---

## 6. Regras de execução (vinculantes)

1. Comparar cada módulo com a referência **da plataforma correta** — nunca usar
   arte desktop como padrão mobile nem o inverso.
2. Não inventar design, não criar referência própria, não substituir aprovada.
3. Não atualizar goldens para mascarar divergência.
4. Não alterar build estável, backups, banco de produção ou schema da `main`.
5. Trabalhar em candidato isolado, preservando o checkpoint e o workspace.
6. Resolver diferença visual sem tocar em regra de negócio ou dado.
7. Faltando referência ou havendo conflito real: registrar e pedir decisão.

---

## 7. Ordem de execução acordada

| # | Frente | Referência | Estado |
|---|---|---|---|
| 1 | Navegação e estrutura mobile | Master mobile (tela 2) | ✅ implementado — aguarda homologação visual |
| 2 | DJ PRO AI | `DJ PRO IA.png`, `C5.6 — UX FINAL DO PLAY` | pronto para plano |
| 3 | Agenda | `Mockup da Agenda OPPER PRO.png` | pronto para plano |
| 4 | Visão Geral e demais módulos | masters de módulo | parcial (P-02) |
| 5 | Validação multi-dispositivo + evidência | — | após 1–4 |
