#!/usr/bin/env node
/**
 * D1.3 — verificação executável da página estática de retorno.
 *
 * Roda o JavaScript REAL de `docs/hosting/whatsapp-signup-return/index.html`
 * num sandbox mínimo (sem navegador, sem rede) e prova o contrato de segurança:
 *
 *   - `postMessage` de origem estranha é ignorado;
 *   - `postMessage` com tipo diferente é ignorado;
 *   - `waba_id`/`phone_number_id` não numéricos são recusados;
 *   - `is_on_biz_app: false` é recusado (não é Coexistence);
 *   - `state` devolvido diferente do enviado bloqueia o relay;
 *   - `code` + `session_info` válidos geram um único POST para 127.0.0.1;
 *   - cancelamento vira `error=user_cancelled`;
 *   - porta do loopback inválida não vira requisição.
 *
 * Uso: node tool/verify_whatsapp_signup_page.mjs
 */
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import vm from 'node:vm';

const here = dirname(fileURLToPath(import.meta.url));
const pagePath = join(here, '..', 'docs', 'hosting', 'whatsapp-signup-return', 'index.html');

const PAGE_ORIGIN = 'https://signup.exemplo.test';
const META_ORIGIN = 'https://www.facebook.com';
const STATE = 'eyJuIjoiYWJjZGVmZ2hpamtsbW5vcHFyc3R1dnd4eXowMTIzNDUiLCJwIjo1NDMyMX0';

let failures = 0;
function check(name, condition, detail) {
  if (condition) {
    console.log(`  ok   ${name}`);
  } else {
    failures++;
    console.log(`  FAIL ${name}${detail ? ` — ${detail}` : ''}`);
  }
}

/** Extrai o conteúdo do último <script> inline da página. */
function extractScript(html) {
  const matches = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
  if (matches.length === 0) throw new Error('script inline não encontrado');
  return matches[matches.length - 1][1];
}

/**
 * Carrega a página num contexto isolado.
 * `search` é a query string inicial (o que o app coloca na URL).
 */
function loadPage(search) {
  const html = readFileSync(pagePath, 'utf8');
  const script = extractScript(html);

  const handlers = new Map();
  const relayCalls = [];
  const storage = new Map();
  const elements = new Map();

  function element(id) {
    if (!elements.has(id)) {
      elements.set(id, {
        id,
        hidden: false,
        textContent: '',
        dataset: {},
        addEventListener: () => {},
      });
    }
    return elements.get(id);
  }

  const window = {
    location: { search, origin: PAGE_ORIGIN, href: PAGE_ORIGIN + '/' + search },
    opener: null,
    sessionStorage: {
      getItem: (k) => (storage.has(k) ? storage.get(k) : null),
      setItem: (k, v) => storage.set(k, String(v)),
      removeItem: (k) => storage.delete(k),
    },
    addEventListener: (type, handler) => {
      const list = handlers.get(type) || [];
      list.push(handler);
      handlers.set(type, list);
    },
    setTimeout: () => 0,
    close: () => {},
  };

  const context = vm.createContext({
    window,
    document: { getElementById: element, createElement: () => ({}), head: { appendChild: () => {} } },
    URLSearchParams,
    JSON,
    Date,
    parseInt,
    console,
    fetch: (url, init) => {
      relayCalls.push({ url, init, body: JSON.parse(init.body) });
      return Promise.resolve({ ok: true, status: 200 });
    },
  });

  vm.runInContext(script, context, { filename: 'whatsapp-signup-return/index.html' });

  function dispatch(type, event) {
    for (const handler of handlers.get(type) || []) handler(event);
  }

  return {
    status: () => element('status').textContent,
    statusTone: () => element('status').dataset.tone,
    relayCalls,
    storage,
    dispatch,
  };
}

const FEATURE_TYPE = 'whatsapp_business_app_onboarding';
const REDIRECT_URI = 'https://signup.exemplo.test/';
const firstLoad = `?app_id=1061129130067263&config_id=1122334455667788&state=${STATE}&api_version=v26.0&loopback_port=54321&feature_type=${FEATURE_TYPE}&session_info_version=3&redirect_uri=${encodeURIComponent(REDIRECT_URI)}`;

function sessionData(overrides = {}) {
  return {
    waba_id: '1804723044302346',
    phone_number_id: '1287165577816965',
    business_id: '2272243830260561',
    is_on_biz_app: true,
    is_embedded_signup: true,
    ...overrides,
  };
}

function finishMessage(data) {
  return { type: 'WA_EMBEDDED_SIGNUP', event: 'FINISH', data };
}

function flash(text) {
  // O relay usa promise; deixa o microtask resolver.
  return Promise.resolve({ text });
}

console.log('D1.3 — página estática de retorno do Embedded Signup');

// 1. Origem estranha é ignorada.
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: 'https://evil.test',
    data: finishMessage(sessionData()),
  });
  await flash();
  check('origem estranha não gera relay', page.relayCalls.length === 0);
}

// 2. Origem com sufixo parecido (`facebook.com.evil.test`) é ignorada.
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: 'https://www.facebook.com.evil.test',
    data: finishMessage(sessionData()),
  });
  await flash();
  check('origem com sufixo falso não gera relay', page.relayCalls.length === 0);
}

// 3. Mensagem com outro `type` é ignorada.
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: { type: 'OTHER', event: 'FINISH', data: sessionData() },
  });
  await flash();
  check('type diferente é ignorado', page.relayCalls.length === 0);
}

// 4. WABA/telefone não numéricos são recusados (nunca "confia").
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: finishMessage(sessionData({ waba_id: 'abc', phone_number_id: 'x' })),
  });
  await flash();
  check(
    'ids não numéricos viram invalid_session_info',
    page.relayCalls.length === 1 &&
      page.relayCalls[0].body.error === 'invalid_session_info',
  );
}

// 5. `is_on_biz_app: false` é recusado (sem Coexistence não há onboarding).
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: finishMessage(sessionData({ is_on_biz_app: false })),
  });
  await flash();
  check(
    'is_on_biz_app=false vira invalid_session_info',
    page.relayCalls.length === 1 &&
      page.relayCalls[0].body.error === 'invalid_session_info',
  );
}

// 6. Cancelamento explícito vira erro, nunca sucesso.
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: { type: 'WA_EMBEDDED_SIGNUP', event: 'CANCEL', data: 'user_cancelled' },
  });
  await flash();
  check(
    'CANCEL vira error=user_cancelled',
    page.relayCalls.length === 1 &&
      page.relayCalls[0].body.error === 'user_cancelled' &&
      !page.relayCalls[0].body.code,
  );
}

// 7. `code` + `session_info` geram UM POST em 127.0.0.1 com state preservado.
{
  const page = loadPage(firstLoad);
  page.dispatch('message', {
    origin: PAGE_ORIGIN,
    data: { type: 'OPPER_WA_CODE', code: 'AQD123', state: STATE },
  });
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: finishMessage(sessionData()),
  });
  await flash();
  const call = page.relayCalls[0];
  check('relay único para 127.0.0.1', page.relayCalls.length === 1 && !!call);
  check(
    'destino é o loopback com a porta do state',
    call && call.url === 'http://127.0.0.1:54321/callback',
    call ? call.url : 'sem chamada',
  );
  check(
    'payload leva code, state e sessionInfo',
    call &&
      call.body.code === 'AQD123' &&
      call.body.state === STATE &&
      JSON.parse(call.body.sessionInfo).phone_number_id === '1287165577816965',
  );
  check(
    'envio é POST text/plain (sem preflight)',
    call && call.init.method === 'POST' && call.init.headers['Content-Type'].startsWith('text/plain'),
  );
  check(
    'state consumido sai do storage',
    [...page.storage.keys()].length === 0,
  );
}

// 8. `code` que volta com state diferente do enviado não vira relay.
{
  const page = loadPage(
    `?code=AQD123&state=eyJuIjoib3V0cm9ub25jZWRlMzJjYXJhY3RlcmVzISEiLCJwIjo1NDMyMX0`,
  );
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: finishMessage(sessionData()),
  });
  await flash();
  check('state divergente bloqueia o relay', page.relayCalls.length === 0);
  check('state divergente avisa na tela', (page.status() || '').length > 0);
}

// 9. Porta fora da faixa não gera requisição.
{
  const page = loadPage(
    `?app_id=1&config_id=2&state=${STATE}&loopback_port=80`,
  );
  page.dispatch('message', {
    origin: PAGE_ORIGIN,
    data: { type: 'OPPER_WA_CODE', code: 'AQD123', state: STATE },
  });
  page.dispatch('message', {
    origin: META_ORIGIN,
    data: finishMessage(sessionData()),
  });
  await flash();
  check('porta inválida não vira requisição', page.relayCalls.length === 0);
  check(
    'porta inválida avisa na tela',
    page.statusTone() === 'error',
    'tone=' + page.statusTone() + ' status=' + page.status(),
  );
}

// 10. O `config_id`/`feature_type` guardados são os que a página usa no FB.login.
{
  const page = loadPage(firstLoad);
  await flash();
  const stored = JSON.parse([...page.storage.values()][0] || '{}');
  check(
    'feature_type de Coexistence é preservado para o FB.login',
    stored.featureType === FEATURE_TYPE,
  );
  check('session_info_version vai como 3', stored.sessionInfoVersion === '3');
  check(
    'redirect_uri limpo (sem query) é preservado para o FB.login',
    stored.redirectUri === REDIRECT_URI,
  );
}

// 11. Sem configuração a página não inicia nada.
{
  const page = loadPage('');
  await flash();
  check('sem state/config não há relay', page.relayCalls.length === 0);
  check('sem state/config avisa na tela', page.statusTone() === 'error');
}

if (failures > 0) {
  console.log(`\n${failures} verificação(ões) falharam`);
  process.exit(1);
}
console.log('\nTodas as verificações da página passaram');
