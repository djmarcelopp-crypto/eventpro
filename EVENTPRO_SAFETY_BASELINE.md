# EVENTPRO — SAFETY BASELINE

Data: 14/08/2026
Branch: `recovery/eventpro-before-ui-recovery`
Commit: `d94b3969602f0a2fd3004c6bf27d0371bc159e36`

## Estado preservado

- **LOTE 1** — Orçamentos (revisões, checklist, diff, impacto operacional, migração v12→v13): presente ✔
- **LOTE 2** — Financeiro Premium (Visão Geral / Lançamentos / Planilha / Recibos + PDF de recibo): presente ✔
- **LOTE 3** — Contratos (cláusulas, revisões, biblioteca de cláusulas, modelos, workflow): presente ✔
- **LOTE 4** — PDF do Contrato (`ContractPdfDocumentBuilder`, `ContractPdfCoordinator`, `ContractVerificationHashBuilder` + QR Code): presente ✔
- **Agenda Pro** — MASTER aprovada (`agendapro_tokens`, `agenda_pro_header`, goldens, modo comercial): presente ✔
- **PDF Orçamentos** — infraestrutura aprovada (`quote_pdf_fonts`, `quote_pdf_logo_loader`, export): presente ✔
- **PDF Contrato** — presente ✔
- **Banco/schema** — schema **v15** (`app_database.dart`) + DAOs LOTE 1–3: presente ✔
- **Serviços / repositories / providers / testes** — presentes ✔
- **Assets / branding** — logo oficial `assets/branding/eventpro_logo.png`: presente ✔
- **UI atual** — shell/navegação restaurados, splash 1.0.0, busca/filtro Orçamentos: presente ✔

## IMPORTANTE

Esta branch é um **BACKUP DE SEGURANÇA**.

Ela **NÃO representa aprovação visual final**.

Foi criada exclusivamente para preservar os LOTES 1–4 e todo o trabalho atual (que antes existia apenas como arquivos untracked) antes de qualquer recuperação visual fase a fase.

## Detalhes do commit

- **Quantidade de arquivos:** 911
- **Resumo:** 195.356 inserções / 12.344 exclusões
- **Working tree após o commit:** limpo (0 alterações pendentes)
