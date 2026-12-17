'use strict';
/**
 * An in-memory stand-in for src/db.js, for the media stream's own tests.
 *
 * It answers exactly the statements media/service.js issues and throws loudly
 * on anything else, so a new query cannot slip past the suite as an empty
 * result. It is a test double for the *data layer only*: the routes, the storage
 * adapter, the SigV4 signer, the image step and the HTTP surface all run for
 * real in the same test, against a signature-verifying S3 stand-in.
 *
 * The real-server path (MySQL + src/server.js + migrations) runs in the same
 * file when a database is reachable; see the last section of stream-media.mjs.
 */
function normalise(sql) {
  return String(sql).replace(/\s+/g, ' ').trim();
}

function createMemoryDb() {
  const tables = { media_assets: [], media_audit: [], settings: [], series: [], episodes: [], episode_dubs: [], sponsors: [] };
  let auditSeq = 1;

  function columnsOf(list) {
    return list.split(',').map((c) => c.trim().replace(/^`|`$/g, ''));
  }

  function matchesWhere(row, clause, params) {
    if (!clause) return true;
    // Only the two shapes the service uses: equality chains, and the LOCATE
    // filename search.
    const locate = /\(LOCATE\(\?, (\w+)\) > 0 OR LOCATE\(\?, (\w+)\) > 0\)/.exec(clause);
    if (locate) {
      const [q1, q2] = params;
      return String(row[locate[1]] || '').includes(q1) || String(row[locate[2]] || '').includes(q2);
    }
    const eqs = clause.split(' AND ').map((part) => part.trim());
    let i = 0;
    for (const eq of eqs) {
      const param = /^`?(\w+)`?=\?$/.exec(eq);
      if (param) {
        if (String(row[param[1]]) !== String(params[i])) return false;
        i += 1;
        continue;
      }
      const literal = /^`?(\w+)`?='([^']*)'$/.exec(eq);
      if (literal) {
        if (String(row[literal[1]]) !== literal[2]) return false;
        continue;
      }
      const nullCheck = /^`?(\w+)`? IS (NOT )?NULL$/.exec(eq);
      if (nullCheck) {
        const isNull = row[nullCheck[1]] === null || row[nullCheck[1]] === undefined;
        if (nullCheck[2] ? isNull : !isNull) return false;
        continue;
      }
      throw new Error(`memory-db: unsupported WHERE term "${eq}"`);
    }
    return true;
  }

  async function all(sql, ...params) {
    const q = normalise(sql);

    if (/^SELECT `key`, `value` FROM settings WHERE `key` IN \(/.test(q)) {
      return tables.settings.filter((r) => params.includes(r.key));
    }
    if (/^SELECT \* FROM media_assets/.test(q)) {
      let clause = '';
      const whereMatch = /WHERE (.+?)(?: ORDER BY| LIMIT|$)/.exec(q);
      if (whereMatch) clause = whereMatch[1];
      let rows = tables.media_assets.filter((r) => matchesWhere(r, clause, params));
      if (/ORDER BY createdAt DESC, id DESC/.test(q)) rows = rows.slice().sort((a, b) => (a.createdAt < b.createdAt ? 1 : a.createdAt > b.createdAt ? -1 : (a.id < b.id ? 1 : -1)));
      const limit = /LIMIT (\d+)/.exec(q);
      const offset = /OFFSET (\d+)/.exec(q);
      if (offset) rows = rows.slice(Number(offset[1]));
      if (limit) rows = rows.slice(0, Number(limit[1]));
      return rows;
    }
    if (/^SELECT COUNT\(\*\) c FROM media_assets/.test(q)) {
      const whereMatch = /WHERE (.+?)(?: ORDER BY| LIMIT|$)/.exec(q);
      const clause = whereMatch ? whereMatch[1] : '';
      return [{ c: tables.media_assets.filter((r) => matchesWhere(r, clause, params)).length }];
    }
    if (/^SELECT kind, COUNT\(\*\) c, COALESCE\(SUM\(sizeBytes\),0\) bytes FROM media_assets GROUP BY kind$/.test(q)) {
      const by = new Map();
      for (const r of tables.media_assets) {
        const cur = by.get(r.kind) || { kind: r.kind, c: 0, bytes: 0 };
        cur.c += 1; cur.bytes += Number(r.sizeBytes || 0);
        by.set(r.kind, cur);
      }
      return [...by.values()];
    }
    if (/^SELECT id FROM (\w+) WHERE LOCATE\(\?, (\w+)\) > 0 LIMIT 20$/.test(q)) {
      const m = /^SELECT id FROM (\w+) WHERE LOCATE\(\?, (\w+)\) > 0 LIMIT 20$/.exec(q);
      const table = tables[m[1]];
      if (!table) return [];
      return table.filter((r) => String(r[m[2]] || '').includes(params[0])).slice(0, 20).map((r) => ({ id: r.id }));
    }
    throw new Error(`memory-db: unsupported SELECT: ${q}`);
  }

  async function get(sql, ...params) {
    const rows = await all(sql, ...params);
    return rows[0];
  }

  async function run(sql, ...params) {
    const q = normalise(sql);

    if (/^INSERT INTO settings\(`key`,`value`\) VALUES\(\?,\?\) ON DUPLICATE KEY UPDATE `value`=VALUES\(`value`\)$/.test(q)) {
      const [key, value] = params;
      const row = tables.settings.find((r) => r.key === key);
      if (row) row.value = value; else tables.settings.push({ key, value });
      return { affectedRows: 1, insertId: 0 };
    }
    if (/^INSERT INTO media_assets\(/.test(q)) {
      const cols = columnsOf(/INSERT INTO media_assets\(([^)]+)\)/.exec(q)[1]);
      const row = {};
      cols.forEach((c, i) => { row[c] = params[i]; });
      tables.media_assets.push(row);
      return { affectedRows: 1, insertId: 0 };
    }
    if (/^UPDATE media_assets SET /.test(q)) {
      const setClause = /^UPDATE media_assets SET (.+?) WHERE id=\?$/.exec(q);
      if (!setClause) throw new Error(`memory-db: unsupported UPDATE: ${q}`);
      const assignments = setClause[1].split(',').map((a) => a.trim());
      const id = params[params.length - 1];
      const row = tables.media_assets.find((r) => r.id === id);
      if (!row) return { affectedRows: 0, insertId: 0 };
      assignments.forEach((a, i) => {
        const m = /^`?(\w+)`?=\?$/.exec(a);
        if (!m) throw new Error(`memory-db: unsupported SET term "${a}"`);
        row[m[1]] = params[i];
      });
      return { affectedRows: 1, insertId: 0 };
    }
    if (/^DELETE FROM media_assets WHERE id=\?$/.test(q)) {
      const before = tables.media_assets.length;
      tables.media_assets = tables.media_assets.filter((r) => r.id !== params[0]);
      return { affectedRows: before - tables.media_assets.length, insertId: 0 };
    }
    if (/^INSERT INTO media_audit\(/.test(q)) {
      const cols = columnsOf(/INSERT INTO media_audit\(([^)]+)\)/.exec(q)[1]);
      const row = { id: auditSeq++ };
      cols.forEach((c, i) => { row[c] = params[i]; });
      tables.media_audit.push(row);
      return { affectedRows: 1, insertId: row.id };
    }
    throw new Error(`memory-db: unsupported statement: ${q}`);
  }

  async function tx(fn) {
    return fn({ all, get, run });
  }

  return { tables, all, get, run, tx, reset() { for (const k of Object.keys(tables)) tables[k] = []; } };
}

module.exports = { createMemoryDb };
