// D1.2 — Tests for the `whatsapp-onboarding` Edge Function (preparação).
//
// Dual-runtime, no network:
//   node supabase/functions/whatsapp-onboarding/whatsapp-onboarding_test.ts
//   deno test supabase/functions/whatsapp-onboarding/whatsapp-onboarding_test.ts
//
// Covers: auth (missing/wrong/unconfigured), dry-run sem chamada à Meta,
// validação de payload, ordem exata das chamadas, `register` só com
// `confirm=REGISTER`, erro da Meta saneado e ausência de vazamento de token.

import {
  handleOnboardingRequest,
  maskPhone,
  runOnboarding,
  safeEqual,
  type WhatsappOnboardingEnv,
} from "./index.ts";

interface RegisteredTest {
  name: string;
  fn: () => void | Promise<void>;
}

const registeredTests: RegisteredTest[] = [];

export function test(name: string, fn: () => void | Promise<void>): void {
  registeredTests.push({ name, fn });
  const denoGlobal = (globalThis as { Deno?: { test: typeof test } }).Deno;
  if (denoGlobal?.test) {
    denoGlobal.test(name, fn);
  }
}

export function assertEquals(actual: unknown, expected: unknown): void {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a !== e) {
    throw new Error(`assertion failed\n  actual:   ${a}\n  expected: ${e}`);
  }
}

export function assert(condition: boolean, message: string): void {
  if (!condition) throw new Error(`assertion failed: ${message}`);
}

const nodeProcess = (globalThis as {
  process?: { argv?: string[]; exitCode?: number };
}).process;

// ------------------------------------------------------------------ harness

const baseEnv: WhatsappOnboardingEnv = {
  WHATSAPP_APP_ID: "1061129130067263",
  WHATSAPP_APP_SECRET: "app-secret-de-teste",
  ONBOARDING_API_KEY: "chave-de-teste",
};

const wabaId = "1804723044302346";
const phoneNumberId = "1287165577816965";
const token = "EAAG-token-que-nao-pode-vazar";

interface Recorded {
  url: string;
  method: string;
  body: string | null;
}

/** Fetch falso que grava a ordem das chamadas e responde por estágio. */
function fakeFetch(
  options: { failAt?: string; errorMessage?: string } = {},
): { impl: typeof fetch; calls: Recorded[] } {
  const calls: Recorded[] = [];
  const impl = ((input: string | URL | Request, init?: RequestInit) => {
    const url = typeof input === "string"
      ? input
      : input instanceof URL
      ? input.toString()
      : input.url;
    const method = (init?.method ?? "GET").toUpperCase();
    calls.push({
      url,
      method,
      body: typeof init?.body === "string" ? init.body : null,
    });

    const failing = (name: string) =>
      options.failAt === name
        ? Promise.resolve(
          new Response(
            JSON.stringify({
              error: {
                code: 100,
                message: options.errorMessage ??
                  "Register endpoint is not available for SMB businesses.",
              },
            }),
            { status: 400 },
          ),
        )
        : null;

    if (url.includes("/oauth/access_token")) {
      return failing("exchange") ??
        Promise.resolve(
          new Response(JSON.stringify({ access_token: token }), {
            status: 200,
          }),
        );
    }
    if (url.includes(`/${wabaId}/subscribed_apps`)) {
      return failing("subscribe") ??
        Promise.resolve(
          new Response(JSON.stringify({ success: true }), { status: 200 }),
        );
    }
    if (url.includes("/register")) {
      return failing("register") ??
        Promise.resolve(
          new Response(JSON.stringify({ success: true }), { status: 200 }),
        );
    }
    if (url.includes(phoneNumberId)) {
      return failing("verify") ??
        Promise.resolve(
          new Response(
            JSON.stringify({
              display_phone_number: "+55 67 9257-2033",
              verified_name: "EventPRO",
              status: "CONNECTED",
              platform_type: "CLOUD_API",
              is_on_biz_app: false,
              name_status: "APPROVED",
            }),
            { status: 200 },
          ),
        );
    }
    return Promise.resolve(new Response("{}", { status: 200 }));
  }) as typeof fetch;
  return { impl, calls };
}

function request(
  body: unknown,
  options: { auth?: string | null; path?: string; method?: string } = {},
): Request {
  const auth = options.auth === undefined ? "Bearer chave-de-teste" : options.auth;
  const headers: Record<string, string> = {
    "Content-Type": "application/json",
  };
  if (auth !== null) headers["Authorization"] = auth;
  return new Request(
    `https://projeto.supabase.co/functions/v1${
      options.path ?? "/whatsapp-onboarding/onboard"
    }`,
    {
      method: options.method ?? "POST",
      headers,
      body: options.method === "GET" ? null : JSON.stringify(body),
    },
  );
}

const validBody = { code: "code-vindo-do-postMessage", wabaId, phoneNumberId, pin: "123456" };

// -------------------------------------------------------------------- tests

test("segurança: sem Bearer responde 401 e não chama a Meta", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request(validBody, { auth: null }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 401);
  assertEquals(calls, []);
});

test("segurança: Bearer errado responde 401 (chapado, sem dica)", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request(validBody, { auth: "Bearer chute" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 401);
  assertEquals(calls, []);
  const body = await response.json() as { error: { code: string } };
  assertEquals(body.error.code, "unauthorized");
});

test("sem chave configurada no ambiente responde 503", async () => {
  const { impl } = fakeFetch();
  const response = await handleOnboardingRequest(
    request(validBody),
    { ...baseEnv, ONBOARDING_API_KEY: undefined, BRIDGE_API_KEY: undefined },
    { fetchImpl: impl },
  );
  assertEquals(response.status, 503);
});

test("BRIDGE_API_KEY serve de fallback quando ONBOARDING_API_KEY não existe", async () => {
  const { impl } = fakeFetch();
  const response = await handleOnboardingRequest(
    request(validBody),
    {
      ...baseEnv,
      ONBOARDING_API_KEY: undefined,
      BRIDGE_API_KEY: "chave-de-teste",
    },
    { fetchImpl: impl },
  );
  assertEquals(response.status, 200);
});

test("dry-run sem confirm devolve plano e não faz nenhuma chamada", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request(validBody),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 200);
  const body = await response.json() as {
    dryRun: boolean;
    steps: { stage: string }[];
  };
  assertEquals(body.dryRun, true);
  assertEquals(body.steps.map((s) => s.stage), [
    "exchange",
    "subscribe",
    "register",
    "verify",
  ]);
  assertEquals(calls, []);
});

test("pin precisa ter exatamente 6 dígitos", async () => {
  const { impl, calls } = fakeFetch();
  for (const pin of ["", "12345", "1234567", "abcdef"]) {
    const response = await handleOnboardingRequest(
      request({ ...validBody, pin }),
      baseEnv,
      { fetchImpl: impl },
    );
    assertEquals(response.status, 400);
  }
  assertEquals(calls, []);
});

test("wabaId/phoneNumberId inválidos são recusados antes da rede", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, wabaId: "abc", phoneNumberId: "" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 400);
  assertEquals(calls, []);
});

test("confirm=EXCHANGE: troca code, assina a WABA e verifica — sem register", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "EXCHANGE" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 200);
  const body = await response.json() as {
    ok: boolean;
    dryRun: boolean;
    steps: { stage: string; ok: boolean }[];
  };
  assertEquals(body.ok, true);
  assertEquals(body.dryRun, false);
  assertEquals(body.steps.map((s) => s.stage), [
    "exchange",
    "subscribe",
    "verify",
  ]);

  // Ordem exata e nenhuma chamada a /register.
  assert(calls[0].url.includes("/oauth/access_token"), "exchange primeiro");
  assertEquals(calls[0].method, "GET");
  assert(calls[1].url.includes(`/${wabaId}/subscribed_apps`), "subscribe segundo");
  assertEquals(calls[1].method, "POST");
  assert(calls.some((c) => c.url.includes("/register")) === false, "sem register");
});

test("confirm=REGISTER: inclui o register com messaging_product e pin", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "REGISTER" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 200);
  const register = calls.find((c) => c.url.includes("/register"));
  assert(Boolean(register), "register foi chamado");
  assertEquals(
    JSON.parse(register!.body ?? "{}"),
    { messaging_product: "whatsapp", pin: "123456" },
  );
});

test("confirm desconhecido cai em dry-run (nunca registra por engano)", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "SIM" }),
    baseEnv,
    { fetchImpl: impl },
  );
  const body = await response.json() as { dryRun: boolean };
  assertEquals(body.dryRun, true);
  assertEquals(calls, []);
});

test("a resposta nunca contém o access_token", async () => {
  const { impl } = fakeFetch();
  for (const confirm of ["EXCHANGE", "REGISTER"]) {
    const response = await handleOnboardingRequest(
      request({ ...validBody, confirm }),
      baseEnv,
      { fetchImpl: impl },
    );
    const text = await response.text();
    assert(!text.includes(token), `token vazou com confirm=${confirm}`);
    assert(!text.includes("app-secret-de-teste"), "secret vazou na resposta");
  }
});

test("o telefone completo é mascarado na verificação", async () => {
  const { impl } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "EXCHANGE" }),
    baseEnv,
    { fetchImpl: impl },
  );
  const text = await response.text();
  assert(!text.includes("9257-2033"), "telefone completo vazou");
  assert(text.includes("****2033"), "máscara esperada ausente");
});

test("erro da Meta no register vira 502 saneado, preservando o código", async () => {
  const { impl } = fakeFetch({ failAt: "register" });
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "REGISTER" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 502);
  const body = await response.json() as {
    ok: boolean;
    steps: { stage: string; ok: boolean; code: number }[];
  };
  assertEquals(body.ok, false);
  const register = body.steps.find((s) => s.stage === "register");
  assert(Boolean(register), "estágio register reportado");
  assertEquals(register!.ok, false);
  assertEquals(register!.code, 100);
});

test("falha na troca de code encerra sem seguir para subscribe", async () => {
  const { impl, calls } = fakeFetch({ failAt: "exchange" });
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "REGISTER" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(response.status, 502);
  assertEquals(calls.length, 1);
  assertEquals(calls[0].url.includes("/oauth/access_token"), true);
});

test("ambiente sem APP_SECRET responde 503 em vez de tentar sem credencial", async () => {
  const { impl, calls } = fakeFetch();
  const response = await handleOnboardingRequest(
    request({ ...validBody, confirm: "EXCHANGE" }),
    { ...baseEnv, WHATSAPP_APP_SECRET: undefined },
    { fetchImpl: impl },
  );
  assertEquals(response.status, 503);
  assertEquals(calls, []);
});

test("rotas: GET responde 405 e caminho desconhecido responde 404", async () => {
  const { impl } = fakeFetch();
  const get = await handleOnboardingRequest(
    request({}, { method: "GET" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(get.status, 405);

  const wrong = await handleOnboardingRequest(
    request(validBody, { path: "/whatsapp-onboarding/qualquer" }),
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(wrong.status, 404);
});

test("runOnboarding: steps reportados em ordem com status HTTP", async () => {
  const { impl } = fakeFetch();
  const result = await runOnboarding(
    { ...validBody, confirm: "REGISTER" },
    baseEnv,
    { fetchImpl: impl },
  );
  assertEquals(result.ok, true);
  assertEquals(result.steps.map((s) => s.stage), [
    "exchange",
    "subscribe",
    "register",
    "verify",
  ]);
});

test("utilitários: safeEqual e maskPhone", () => {
  assertEquals(safeEqual("abc", "abc"), true);
  assertEquals(safeEqual("abc", "abd"), false);
  assertEquals(safeEqual("abc", "abcdef"), false);
  assertEquals(maskPhone("+55 67 9257-2033"), "****2033");
  assertEquals(maskPhone("12"), "****");
});

// ------------------------------------------------------------------- runner

const isMain = Boolean(
  nodeProcess?.argv?.[1]?.endsWith("whatsapp-onboarding_test.ts"),
);

if (isMain) {
  let failed = 0;
  for (const t of registeredTests) {
    try {
      await t.fn();
      console.log(`ok - ${t.name}`);
    } catch (error) {
      failed++;
      console.error(`not ok - ${t.name}`);
      console.error(String(error));
    }
  }
  console.log(`${registeredTests.length - failed}/${registeredTests.length} passed`);
  if (failed > 0) {
    console.error(`${failed} test(s) failed`);
    if (nodeProcess) nodeProcess.exitCode = 1;
  }
}
