// D1.4 — store do bridge de TESTE, persistido em arquivo JSON.
//
// Por que não Supabase: o ambiente de teste não pode escrever no projeto de
// produção nem depender dos secrets dele. Um arquivo local dá o que o teste
// precisa e nada mais:
//
//   * sobrevive a reinício do processo (persistência de verdade, não memória);
//   * mantém `wamid` único (deduplicação verificável);
//   * é inspecionável a olho nu para evidência.
//
// O arquivo fica em `tool/whatsapp_test/data/` e é ignorado pelo git.
// Contém números de telefone do destinatário de teste — por isso nunca é
// commitado nem compartilhado.

import { mkdir, readFile, rename, writeFile } from 'node:fs/promises';
import { dirname, join } from 'node:path';

const EMPTY = { conversations: {}, messages: [], contacts: {}, counters: {} };

export class FileStore {
  /**
   * @param {string} filePath caminho do JSON de estado
   */
  constructor(filePath) {
    this.filePath = filePath;
    this.state = structuredClone(EMPTY);
    this._writing = Promise.resolve();
    this.loaded = false;
  }

  async load() {
    try {
      const raw = await readFile(this.filePath, 'utf8');
      const parsed = JSON.parse(raw);
      this.state = {
        conversations: parsed.conversations ?? {},
        messages: Array.isArray(parsed.messages) ? parsed.messages : [],
        contacts: parsed.contacts ?? {},
        counters: parsed.counters ?? {},
        // Round-trip preserva o formato esperado pelos testes de retomada.
      };
    } catch (error) {
      if (error?.code !== 'ENOENT') throw error;
      this.state = structuredClone(EMPTY);
    }
    this.loaded = true;
    return this;
  }

  /// Grava de forma atômica (write + rename) e serializa as gravações para
  /// que duas requisições simultâneas não se sobrescrevam.
  _persist() {
    this._writing = this._writing.then(async () => {
      await mkdir(dirname(this.filePath), { recursive: true });
      const tmp = `${this.filePath}.${process.pid}.tmp`;
      await writeFile(tmp, JSON.stringify(this.state, null, 2), 'utf8');
      await rename(tmp, this.filePath);
    });
    return this._writing;
  }

  async findMessageByWamid(wamid) {
    return this.state.messages.find((m) => m.wamid === wamid) ?? null;
  }

  async createConversationIfMissing(contactIdentifier) {
    const existing = this.state.conversations[contactIdentifier];
    if (existing) return existing;
    const id = `conv-${Object.keys(this.state.conversations).length + 1}`;
    this.state.conversations[contactIdentifier] = id;
    await this._persist();
    return id;
  }

  async insertMessage(record) {
    // Espelha a constraint UNIQUE(wamid) do banco real: um wamid repetido não
    // cria linha nova. O bridge já checa antes, isto é a segunda barreira.
    if (this.state.messages.some((m) => m.wamid === record.wamid)) return;
    this.state.messages.push(record);
    await this._persist();
  }

  async listPendingMessages(limit) {
    return this.state.messages
      .filter((m) => m.direction === 'inbound' && m.status === 'pending')
      .slice(0, limit);
  }

  async markProcessed(messageIds) {
    const set = new Set(messageIds);
    for (const message of this.state.messages) {
      if (set.has(message.id)) message.status = 'processed';
    }
    await this._persist();
  }

  async insertOutbound(record) {
    if (this.state.messages.some((m) => m.wamid === record.wamid)) return;
    this.state.messages.push(record);
    await this._persist();
  }

  async syncContact(change) {
    if (change.action === 'remove') {
      delete this.state.contacts[change.phoneNumber];
    } else {
      this.state.contacts[change.phoneNumber] = change.fullName;
    }
    await this._persist();
  }

  /// Resumo sem dados pessoais — serve para evidência e para o `/health`.
  summary() {
    const inbound = this.state.messages.filter((m) => m.direction === 'inbound');
    const outbound = this.state.messages.filter((m) => m.direction === 'outbound');
    return {
      conversations: Object.keys(this.state.conversations).length,
      inbound: inbound.length,
      outbound: outbound.length,
      pending: inbound.filter((m) => m.status === 'pending').length,
      duplicateWamids: this.state.messages.length - new Set(this.state.messages.map((m) => m.wamid)).size,
      contacts: Object.keys(this.state.contacts).length,
    };
  }
}

export function defaultStorePath(baseDir) {
  return join(baseDir, 'data', 'bridge-state.json');
}
