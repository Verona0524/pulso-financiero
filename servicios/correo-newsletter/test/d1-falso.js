// Imitación mínima de Cloudflare D1 sobre node:sqlite, solo para las pruebas.
import { DatabaseSync } from 'node:sqlite';
import { readFileSync } from 'node:fs';

class Sentencia {
  constructor(db, sql, args = []) {
    this.db = db;
    this.sql = sql;
    this.args = args;
  }
  bind(...args) {
    return new Sentencia(this.db, this.sql, args);
  }
  async first() {
    return this.db.prepare(this.sql).get(...this.args) ?? null;
  }
  async all() {
    return { results: this.db.prepare(this.sql).all(...this.args) };
  }
  async run() {
    this.db.prepare(this.sql).run(...this.args);
    return { success: true };
  }
}

export function d1Falso() {
  const db = new DatabaseSync(':memory:');
  db.exec(readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
  return {
    raw: db,
    prepare: (sql) => new Sentencia(db, sql),
    batch: async (sentencias) => {
      db.exec('BEGIN');
      try {
        for (const s of sentencias) await s.run();
        db.exec('COMMIT');
      } catch (e) {
        db.exec('ROLLBACK');
        throw e;
      }
    },
  };
}
