# Visual AI Premium — Índice do PLAY

**Status:** 🟢 PLAY PRONTO PARA IMPLEMENTAÇÃO (arquitetura documentada; implementação NÃO iniciada)

## Documentos

| Arquivo | Conteúdo |
|---------|----------|
| [`PLAY-VISUAL-AI-PREMIUM.md`](./PLAY-VISUAL-AI-PREMIUM.md) | Documento principal do PLAY (12 seções + gates + relação com StudioPro3D) |
| [`AUDITORIA-FOUNDATION.md`](./AUDITORIA-FOUNDATION.md) | Evidências da auditoria da Visual AI Foundation existente |

## Resumo executivo

O PLAY **Visual AI Premium** formaliza o fluxo `ORÇAMENTO REAL → IA DE IMAGEM → RENDER PREMIUM CINEMATOGRÁFICO → APRESENTAÇÃO`, **evoluindo e organizando** a **Visual AI Foundation já implementada** em `lib/features/visual_preview/` (Alibaba Cloud → Model Studio, modelo `wan2.7-image-pro`).

Princípios centrais:
- **Fonte da verdade** = orçamento real do EventPRO (IA nunca é fonte de dados).
- **Fidelidade controlada** (IA não inventa equipamentos; mitigação honesta; sem garantia absoluta).
- **Serviços** sem representação visual obrigatória.
- **Imagem estática premium** como núcleo do MVP — **sem** Babylon.js/WebView/FPS.
- **Independente** do StudioPro3D / PLAY 015-C (que permanece 🧊 APROVADO E CONGELADO, FASE 1 NÃO INICIADA).

## Gate

🟢 **PLAY PRONTO PARA IMPLEMENTAÇÃO** — aguarda **aprovação explícita do PO** para iniciar a implementação. Nenhuma implementação foi feita nesta etapa.
