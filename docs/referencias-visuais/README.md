# Biblioteca visual oficial — OPPER PRO

Índice único de todas as referências visuais do projeto, para consulta **obrigatória
antes de implementar ou alterar qualquer módulo**.

Gerada em 25/10/2026. **Somente documentação**: nenhum original foi renomeado,
movido, sobrescrito ou excluído; nenhum código, banco ou build foi alterado.

---

## Como consultar

| Quero… | Abrir |
|---|---|
| Ver miniaturas e caminhos, filtrando por status/módulo | **`catalogo.html`** (navegador) |
| Ler o catálogo por módulo, com miniaturas embutidas | `CATALOGO.md` |
| Conferir nome, caminho, resolução, formato e md5 de tudo | `INVENTARIO.md` |
| Ver o que está em conflito ou sem aprovação | `CONFLITOS.md` |
| Consumir os dados de forma programática | `inventario.json` |

Abrir o catálogo visual:

```bash
open docs/referencias-visuais/catalogo.html
```

---

## Fontes inventariadas

| Fonte | Caminho | Arquivos |
|---|---|---|
| Mesa do Mac | `~/Desktop` | 5 presentes (6 inventariados) |
| Biblioteca mestra | `EVENTPRO_MASTER_VISUAL_REFERENCE/` | 35 |
| **Total presente** | | **40 de 41** |

> **Atualização 25/10 22:32:** a Mesa passou de 6 para 5 arquivos —
> `Painel OPPER PRO em Múltiplas Plataformas.png` não está mais lá (fora da
> Lixeira). Ver pendência **P-03** em `DIRETRIZ.md`.

> **Autoridade vigente:** qual referência vale para qual plataforma está em
> **`DIRETRIZ.md`**. Em caso de divergência com este README, vale `DIRETRIZ.md`.

Há duas cópias da biblioteca no disco (`eventpro/` e `eventpro-checkpoint-fin2/`);
são **idênticas** — a de `eventpro/` é a canônica.

Nenhuma duplicata exata entre os 41 arquivos: todos têm md5 distinto, inclusive os
de nome parecido.

---

## Regra de autoridade

Referência aprovada é **padrão de execução**, não inspiração. A hierarquia é:

1. **APROVADA EM USO** — arquivo já embarcado no app (md5 conferido contra `assets/`).
   É a verdade do que está em produção.
2. **MASTER VIGENTE** — referência formal da tela do módulo.
3. **COMPLEMENTAR** — apoio (arte, hero, PDF). Orienta, não define a tela.
4. **VARIANTE** — mesma família, versão diferente/anterior.
5. **ESTUDO** — exploração. Não normativo.
6. **PENDENTE** — sem aprovação formal ou em conflito. **Não usar como padrão.**

Uma arte nunca se torna oficial por estar no acervo. Promoção exige decisão
registrada do Product Owner.

---

## Situação do acervo

| Status | Qtd |
|---|---|
| APROVADA EM USO | 4 |
| MASTER VIGENTE | 12 |
| COMPLEMENTAR | 8 |
| VARIANTE | 8 |
| ESTUDO | 5 |
| PENDENTE | 4 |
| **Total** | **41** |

### Cobertura por módulo

| Módulo | Referência | Situação |
|---|---|---|
| Identidade / logos | ✅ 4 em uso + variantes | aprovada |
| Splash | ✅ derivada do logo prata/dourado | aprovada em uso |
| Login | ❌ | **lacuna** |
| Visão Geral | ⚠️ 1 mockup + 1 painel | **pendente (C-02)** |
| DJ PRO AI | ✅ tela + Play | master vigente |
| Agenda | ✅ master + 3 variantes | master vigente |
| Clientes | ✅ | master vigente |
| Catálogo | ✅ itens + pacotes | master vigente |
| Orçamentos | ✅ | master vigente |
| Contratos | ✅ tela + cláusulas + 2 modelos | master vigente |
| Recibos | ✅ | master vigente |
| Financeiro | ✅ | master vigente |
| Estoque | ✅ | master vigente |
| Equipe | ❌ | **lacuna** |
| Operações e Logística | ❌ | **lacuna** |
| Relatórios | ⚠️ só embutido no Financeiro | parcial |
| Configurações | ❌ | **lacuna** |
| Mac | ⚠️ 1 arte com janela desktop | **pendente (P-02)** |
| Windows | ❌ | **lacuna (P-02)** |
| iPhone / Android | ✅ `Painel Premium do Opper Pro.png` | **MASTER MOBILE/TABLET** |
| Tablets | ✅ mesma prancha, adaptação responsiva | **MASTER MOBILE/TABLET** |

---

## Bloqueios que impedem avanço

### C-01 · Prancha mobile — ✅ ENCERRADO em 25/10/2026 22:36

O Product Owner ratificou **`Painel Premium do Opper Pro.png`** (Mesa do Mac)
como **MASTER MOBILE/TABLET** de iPhone, Android, iPad e tablets Android.

Registro de correção: a análise anterior descrevia esse arquivo como “painel
desktop”. **Era um erro** — a prancha contém **5 telas de celular em retrato**
(≈285×584 px cada, proporção 0,488). Ver `DIRETRIZ.md`.

O bloqueio deixa de existir. **P-01 foi resolvido em 26/10/2026**: a barra
inferior está implementada com os cinco destinos definidos em `DIRETRIZ.md`,
usando apenas rotas já existentes (sem módulo novo) e preservando a gaveta como
índice completo. Evidência e relatório em
`docs/evidence/f4/mobile-shell/RELATORIO.md`.

### Pendências vivas

P-02 (master Mac vs. Windows), P-03 (arquivo removido da Mesa), P-04
(identidade das telas 3–5) — todas em `DIRETRIZ.md`.

### Demais conflitos

C-02 (Visão Geral), C-03 (duas famílias de marca), C-04 (4 Agendas),
C-05 (marca PPX ONE), C-06 (módulos sem referência), C-07 (Play sem captura).
Todos em `CONFLITOS.md`, aguardando decisão.

---

## Regras de utilização

1. Antes de tocar em um módulo, abra sua referência em `catalogo.html`.
2. Se o status for **PENDENTE**, **pare** e peça decisão — não implemente.
3. Reproduza layout, hierarquia, proporções e identidade aprovados.
4. Não invente elementos, não faça redesign por iniciativa própria.
5. Não atualize golden/reference para mascarar regressão.
6. Adapte responsivamente preservando a intenção visual e a usabilidade.

---

## Manutenção

- Os caminhos no catálogo são **absolutos** e apontam para os originais.
- Novas referências entram como **PENDENTE** até aprovação explícita.
- Miniaturas em `miniaturas/` são derivadas (não substituem os originais).
- Para regenerar: `python3 /tmp/build_library.py && python3 /tmp/gen_docs.py`
  (scripts de apoio; não fazem parte do app).
