# Atualização do aplicativo oficial — fluxo seguro

Procedimento operacional para levar uma correção homologada até o app do dia a dia
(`~/OPPERAI-OFICIAL/OPPERAI.app`) sem arriscar o banco oficial
(`com.example.eventpro`).

---

## 1. Por que a homologação não pode ser copiada para o oficial

O bundle id é a chave do App Sandbox: é ele que decide qual container — e
portanto qual banco — o app abre.

| Build | Bundle id | Container / banco |
|-------|-----------|-------------------|
| Homologação | `com.example.eventpro.homolog<N>` | container isolado de teste |
| Oficial | `com.example.eventpro` | banco real do usuário |

Copiar `OPPER PRO HOMOLOG N.app` para o lugar do oficial **não promove nada**:
o app continuaria abrindo o container de homologação (ou nenhum). Promover é
**recompilar com a identidade oficial**.

---

## 2. Etapas

### 2.1 Antes de empacotar

```bash
flutter analyze          # 0 issues
flutter test             # suíte completa verde
```

### 2.2 Homologação (identidade isolada)

```bash
scripts/package_homolog_macos.sh 114
```

O script:

1. troca `PRODUCT_NAME` / `PRODUCT_BUNDLE_IDENTIFIER` em
   `macos/Runner/Configs/AppInfo.xcconfig` **temporariamente**;
2. compila com `env.beta.json` (e `env.alibaba.json` / `env.image.json`, se
   existirem);
3. falha se `DJPROAI_ENDPOINT` / `DJPROAI_SECRET` não estiverem no binário;
4. restaura `AppInfo.xcconfig` e confere o SHA-256 original;
5. entrega `~/OPPERAI-OFICIAL/HOMOLOGACAO/0.3.8+114/` com `.app` + `VERSAO.txt`.

Validação no app: abrir o `OPPER PRO HOMOLOG 114.app`, conferir que o canto do
container é o de homologação e exercitar o fluxo corrigido (criar cópia de um
orçamento e conferir itens, preços, desconto e total).

### 2.3 Promoção (identidade oficial)

Somente depois da homologação aprovada:

```bash
scripts/promote_official_macos.sh --build 114 --confirm
```

O script:

1. **backup primeiro** — app atual + banco + SHA-256 em
   `~/OPPERAI-OFICIAL/BACKUPS/PRE-PROMOCAO-0.3.8+114-<data>/`;
2. compila `--release` com o bundle id oficial;
3. repete a guarda de credenciais;
4. recusa instalar se o bundle id não for `com.example.eventpro`;
5. instala de forma atômica (staging → troca) e confere bundle/build/binário;
6. grava as instruções de rollback ao lado do backup.

### 2.4 Rollback

As instruções ficam em `BACKUPS/PRE-PROMOCAO-.../IDENTIFICACAO.txt`:

```bash
rm -rf ~/OPPERAI-OFICIAL/OPPERAI.app
ditto ~/OPPERAI-OFICIAL/BACKUPS/<backup>/OPPERAI-ANTES.app \
      ~/OPPERAI-OFICIAL/OPPERAI.app
cp ~/OPPERAI-OFICIAL/BACKUPS/<backup>/eventpro.sqlite \
   ~/Library/Containers/com.example.eventpro/Data/Library/Application\ Support/com.example.eventpro/eventpro/db/eventpro.sqlite
```

O banco só precisa ser restaurado se a promoção tiver rodado o app e alterado
dados. O backup do banco existe para que a reversão seja completa.

---

## 3. Regras permanentes

- **Nunca** usar o bundle id oficial em build de teste.
- **Nunca** promover sem `--confirm` e sem backup verificado.
- **Nunca** editar `AppInfo.xcconfig` de forma permanente: os scripts restauram
  e conferem o hash.
- A promoção **não** faz push nem merge; é operação local, reversível.
