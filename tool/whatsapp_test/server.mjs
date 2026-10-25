// D1.4 — servidor do bridge de TESTE.
//
// Reaproveita **o bridge de produção sem alterá-lo**: importa `handleRequest`
// de `supabase/functions/whatsapp-bridge/index.ts` e injeta um store em arquivo
// local. Nenhuma linha do código de produção muda, nenhum secret do Supabase é
// lido, nenhuma escrita vai para o projeto de produção.
//
//   Node 26 executa o TypeScript do bridge por type-stripping nativo.
//
// Rotas (idênticas às de produção, para o app não notar diferença):
//   GET  /            handshake do webhook (hub.mode/hub.verify_token)
//   POST /            entrega do webhook (X-Hub-Signature-256 obrigatório)
//   GET  /inbox       pendentes (Bearer BRIDGE_API_KEY)
//   POST /reply       resposta via Graph API (Bearer)
//   POST /processed   marca como tratadas (Bearer)
//
// Rotas exclusivas do harness local (nunca existem em produção):
//   GET  /health      estado do ambiente, sem segredo e sem telefone
//   GET  /_state      resumo do store (Bearer) — evidência de persistência

import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { defaultStorePath, FileStore } from './store.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const repoRoot = join(here, '..', '..');
const bridgeEntry = join(repoRoot, 'supabase', 'functions', 'whatsapp-bridge', 'index.ts');

/** Lê `.env.local` de forma tolerante (sem dependência externa). */
async function loadEnvFile(path) {
  const env = {};
  if (!existsSync(path)) return env;
  const raw = await readFile(path, 'utf8');
  for (const line of raw.split('\n')) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq === -1) continue;
    const key = trimmed.slice(0, eq).trim();
    let value = trimmed.slice(eq + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    if (key) env[key] = value;
  }
  return env;
}

function maskPhone(phone) {
  if (!phone) return '(vazio)';
  const digits = String(phone).replace(/\D/g, '');
  if (digits.length <= 4) return `***${digits}`;
  return `***${digits.slice(-4)}`;
}

async function main() {
  const envFile = process.env.TEST_BRIDGE_ENV_FILE ?? join(here, '.env.local');
  const fileEnv = await loadEnvFile(envFile);
  const env = { ...fileEnv, ...process.env };

  const port = Number(env.TEST_BRIDGE_PORT ?? 8787);
  const dryReply = env.TEST_BRIDGE_DRY_REPLY === '1';

  // O bridge de produção espera exatamente estes nomes.
  const bridgeEnv = {
    WHATSAPP_VERIFY_TOKEN: env.WHATSAPP_VERIFY_TOKEN,
    WHATSAPP_APP_SECRET: env.WHATSAPP_APP_SECRET,
    WHATSAPP_ACCESS_TOKEN: env.WHATSAPP_ACCESS_TOKEN,
    WHATSAPP_PHONE_NUMBER_ID: env.WHATSAPP_PHONE_NUMBER_ID,
    BRIDGE_API_KEY: env.BRIDGE_API_KEY,
    // Ausentes de propósito: sem SUPABASE_*, o store de produção nunca é usado.
    WHATSAPP_CORS_ORIGINS: env.WHATSAPP_CORS_ORIGINS,
  };

  const missing = Object.entries({
    WHATSAPP_VERIFY_TOKEN: bridgeEnv.WHATSAPP_VERIFY_TOKEN,
    WHATSAPP_APP_SECRET: bridgeEnv.WHATSAPP_APP_SECRET,
    WHATSAPP_ACCESS_TOKEN: bridgeEnv.WHATSAPP_ACCESS_TOKEN,
    WHATSAPP_PHONE_NUMBER_ID: bridgeEnv.WHATSAPP_PHONE_NUMBER_ID,
    BRIDGE_API_KEY: bridgeEnv.BRIDGE_API_KEY,
  })
    .filter(([, value]) => !value)
    .map(([key]) => key);

  if (missing.length > 0) {
    console.error(
      `[test-bridge] faltam variáveis em ${envFile}: ${missing.join(', ')}`,
    );
    console.error('[test-bridge] copie tool/whatsapp_test/.env.example e preencha.');
    process.exit(1);
  }

  // Guarda de segurança do ambiente de teste: recusa-se a apontar para o
  // número comercial. Um teste que "funciona" no número errado destruiria a
  // premissa de que o número de produção está intocado.
  const COMMERCIAL_PHONE_ID = '1287165577816965';
  if (bridgeEnv.WHATSAPP_PHONE_NUMBER_ID === COMMERCIAL_PHONE_ID) {
    console.error(
      '[test-bridge] RECUSADO: WHATSAPP_PHONE_NUMBER_ID é o número comercial ' +
        `(${COMMERCIAL_PHONE_ID}). Este ambiente é só para o número de teste da Meta.`,
    );
    process.exit(1);
  }

  // O estado acompanha o arquivo de ambiente, não o diretório do script.
  // Sem isso, uma simulação (que usa env temporário) contaminaria o store do
  // ambiente real — e a evidência passaria a mentir.
  const stateFile = env.TEST_BRIDGE_STATE_FILE ??
    defaultStorePath(dirname(envFile));
  const store = await new FileStore(stateFile).load();
  const { handleRequest } = await import(bridgeEntry);

  let dryRunOutbound = [];
  const graphFetch = dryReply
    ? async (input, init) => {
        // Modo seco: registra a intenção e devolve sucesso local. Nada sai
        // para a Meta. Serve para validar app→bridge sem enviar mensagem.
        const url = typeof input === 'string' ? input : input.url;
        const body = init?.body ? JSON.parse(String(init.body)) : null;
        dryRunOutbound.push({
          at: new Date().toISOString(),
          url,
          to: body?.to ? maskPhone(body.to) : null,
          textLength: body?.text?.body?.length ?? 0,
        });
        const { mkdir, writeFile } = await import('node:fs/promises');
        const dryFile = join(dirname(stateFile), 'outbound_dryrun.json');
        await mkdir(dirname(dryFile), { recursive: true });
        await writeFile(
          dryFile,
          JSON.stringify(dryRunOutbound, null, 2),
          'utf8',
        );
        return new Response(
          JSON.stringify({
            messaging_product: 'whatsapp',
            contacts: [{ wa_id: body?.to ?? '000' }],
            messages: [{ id: `wamid.DRYRUN-${Date.now()}` }],
          }),
          { status: 200, headers: { 'content-type': 'application/json' } },
        );
      }
    : fetch;

  const deps = { store, fetchImpl: graphFetch };

  const server = createServer(async (req, res) => {
    const chunks = [];
    for await (const chunk of req) chunks.push(chunk);
    const body = chunks.length > 0 ? Buffer.concat(chunks) : undefined;

    const url = new URL(req.url ?? '/', `http://127.0.0.1:${port}`);

    // ---- rotas exclusivas do harness -------------------------------------
    if (url.pathname === '/health') {
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(
        JSON.stringify({
          ok: true,
          mode: 'test-bridge',
          dryReply,
          phoneNumberId: bridgeEnv.WHATSAPP_PHONE_NUMBER_ID,
          hasAppSecret: Boolean(bridgeEnv.WHATSAPP_APP_SECRET),
          hasAccessToken: Boolean(bridgeEnv.WHATSAPP_ACCESS_TOKEN),
          store: store.summary(),
        }),
      );
      return;
    }
    if (url.pathname === '/_state') {
      const auth = req.headers.authorization ?? '';
      if (auth !== `Bearer ${bridgeEnv.BRIDGE_API_KEY}`) {
        res.writeHead(401, { 'content-type': 'application/json' });
        res.end(JSON.stringify({ error: { code: 'unauthorized' } }));
        return;
      }
      res.writeHead(200, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ summary: store.summary(), dryRunOutbound }));
      return;
    }

    // ---- o bridge real assume daqui --------------------------------------
    const bridgeUrl = `http://127.0.0.1:${port}${url.pathname}${url.search}`;
    const request = new Request(bridgeUrl, {
      method: req.method,
      headers: req.headers,
      body: req.method === 'GET' || req.method === 'HEAD' ? undefined : body,
    });

    let response;
    try {
      response = await handleRequest(request, bridgeEnv, deps);
    } catch (error) {
      console.error(`[test-bridge] erro em ${req.method} ${url.pathname}:`, error?.message ?? error);
      res.writeHead(500, { 'content-type': 'application/json' });
      res.end(JSON.stringify({ error: { code: 'internal_error' } }));
      return;
    }

    res.writeHead(response.status, Object.fromEntries(response.headers));
    res.end(Buffer.from(await response.arrayBuffer()));
  });

  server.listen(port, '127.0.0.1', () => {
    console.log(`[test-bridge] escutando em http://127.0.0.1:${port}`);
    console.log(`[test-bridge] phone_number_id de teste: ${bridgeEnv.WHATSAPP_PHONE_NUMBER_ID}`);
    console.log(`[test-bridge] dry-reply: ${dryReply ? 'SIM (nada é enviado)' : 'NÃO (ida e volta real)'}`);
    console.log(`[test-bridge] store: ${stateFile}`);
    console.log('[test-bridge] pronto — Ctrl+C para encerrar');
  });

  const shutdown = () => {
    console.log('\n[test-bridge] encerrando…');
    server.close(() => process.exit(0));
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

main().catch((error) => {
  console.error('[test-bridge] falha ao iniciar:', error?.message ?? error);
  process.exit(1);
});
