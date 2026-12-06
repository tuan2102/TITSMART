#!/usr/bin/env node
/**
 * BƯỚC 2/2 - ĐẨY DỮ LIỆU datasets/*.csv LÊN SUPABASE
 * ---------------------------------------------------------------------------
 * Yêu cầu: Node 18+ (không cần cài thư viện). Đã chạy 01_schema.sql trên project.
 *
 * Lấy khóa: Supabase Dashboard > Project Settings > API Keys
 *   - "secret" key (sb_secret_...) hoặc key "service_role" (legacy, eyJ...).
 *   - KHÔNG dùng anon / publishable key: RLS sẽ chặn ghi.
 *
 * Chạy (PowerShell, đứng ở thư mục Titsmart_task):
 *   $env:SUPABASE_SERVICE_ROLE_KEY = "sb_secret_..."
 *   node database/supabase-import/02_import_csv.cjs
 *
 * Tùy chọn:
 *   --url <https://xxx.supabase.co>   project đích (mặc định: ahblddxdwdhamwpnyzih)
 *   --key <key>                       thay cho biến môi trường SUPABASE_SERVICE_ROLE_KEY
 *   --only tasks,projects             chỉ nạp vài bảng
 *   --dry-run                         chỉ đọc & kiểm tra CSV, không gửi gì lên Supabase
 *
 * Chạy lại nhiều lần vẫn an toàn: dữ liệu được upsert theo cột id
 * (dòng đã có thì cập nhật, chưa có thì thêm), không tạo bản trùng.
 */
'use strict';

const fs = require('fs');
const path = require('path');

const DEFAULT_URL = 'https://ahblddxdwdhamwpnyzih.supabase.co';
const DATASETS_DIR = path.resolve(__dirname, '../../datasets');
const SCHEMA_FILE = path.join(__dirname, '01_schema.sql');

// Thứ tự nạp: bảng được tham chiếu (khóa ngoại) phải nạp trước.
const TABLE_ORDER = [
  'engineers', 'projects', 'project_members', 'tasks', 'materials',
  'inventory_transactions', 'issues', 'issue_timeline_logs', 'material_plans',
  'purchasing_plans', 'expenses', 'labor_payrolls', 'document_tracks',
  'field_logs', 'activity_logs', 'notifications', 'direct_messages', 'app_versions',
];

const MAX_ROWS_PER_REQUEST = 500;
const MAX_BYTES_PER_REQUEST = 2 * 1024 * 1024;

// ---------------------------------------------------------------------------
// Đọc kiểu cột từ 01_schema.sql ("ADD COLUMN IF NOT EXISTS <tên> <KIỂU>")
// ---------------------------------------------------------------------------
function loadColumnTypes(sqlText) {
  const types = {};
  const createRe = /CREATE TABLE IF NOT EXISTS public\.(\w+)\s*\(([^;]*?)\);/g;
  for (const m of sqlText.matchAll(createRe)) {
    const cols = (types[m[1]] = types[m[1]] || {});
    for (const c of m[2].matchAll(/(?:^|[(,])\s*"?(\w+)"?\s+([A-Z]+(?:\[\])?)/g)) {
      if (c[1] !== 'PRIMARY') cols[c[1]] = c[2];
    }
  }
  const alterRe = /ALTER TABLE public\.(\w+)\s+(ADD COLUMN[^;]*);/g;
  for (const m of sqlText.matchAll(alterRe)) {
    const cols = (types[m[1]] = types[m[1]] || {});
    for (const c of m[2].matchAll(/ADD COLUMN IF NOT EXISTS\s+"?(\w+)"?\s+([A-Z]+(?:\[\])?)/g)) {
      cols[c[1]] = c[2];
    }
  }
  return types;
}

// ---------------------------------------------------------------------------
// Đọc CSV (RFC 4180). Giữ lại thông tin ô có nằm trong dấu "" hay không:
// trong file export, ô trống không có dấu nháy = NULL, còn "" = chuỗi rỗng.
// ---------------------------------------------------------------------------
function parseCsv(text) {
  if (text.charCodeAt(0) === 0xfeff) text = text.slice(1);
  const rows = [];
  let row = [];
  let field = '';
  let quoted = false;
  let inQuotes = false;
  let i = 0;
  const pushField = () => { row.push({ v: field, q: quoted }); field = ''; quoted = false; };
  const pushRow = () => { pushField(); if (!(row.length === 1 && row[0].v === '' && !row[0].q)) rows.push(row); row = []; };
  while (i < text.length) {
    const ch = text[i];
    if (inQuotes) {
      if (ch === '"') {
        if (text[i + 1] === '"') { field += '"'; i += 2; continue; }
        inQuotes = false; i++; continue;
      }
      field += ch; i++; continue;
    }
    if (ch === '"' && field === '') { inQuotes = true; quoted = true; i++; continue; }
    if (ch === ',') { pushField(); i++; continue; }
    if (ch === '\r' && text[i + 1] === '\n') { pushRow(); i += 2; continue; }
    if (ch === '\n') { pushRow(); i++; continue; }
    field += ch; i++;
  }
  if (inQuotes) throw new Error('CSV lỗi: thiếu dấu " đóng ở cuối file');
  if (field !== '' || quoted || row.length) pushRow();
  return rows;
}

// Mảng Postgres dạng {A,B,"C D"} -> ['A','B','C D']
function parsePgArray(s) {
  const t = s.trim();
  if (t.startsWith('[')) return JSON.parse(t);
  if (!t.startsWith('{') || !t.endsWith('}')) throw new Error(`không phải mảng Postgres: ${s.slice(0, 60)}`);
  const body = t.slice(1, -1);
  const out = [];
  if (body === '') return out;
  let cur = '';
  let inQ = false;
  let wasQ = false;
  for (let i = 0; i < body.length; i++) {
    const ch = body[i];
    if (inQ) {
      if (ch === '\\') { cur += body[++i]; continue; }
      if (ch === '"') { inQ = false; continue; }
      cur += ch;
    } else if (ch === '"') { inQ = true; wasQ = true; }
    else if (ch === ',') { out.push(!wasQ && cur === 'NULL' ? null : cur); cur = ''; wasQ = false; }
    else cur += ch;
  }
  out.push(!wasQ && cur === 'NULL' ? null : cur);
  return out;
}

function convertValue(cell, type, table, col) {
  const { v, q } = cell;
  if (v === '' && !q) return null; // ô trống không nháy = NULL
  switch (type) {
    case 'TEXT':
      return v;
    case 'BOOLEAN': {
      const s = v.toLowerCase();
      if (s === 't' || s === 'true') return true;
      if (s === 'f' || s === 'false') return false;
      if (s === '') return null;
      throw new Error(`${table}.${col}: giá trị boolean không hợp lệ "${v}"`);
    }
    case 'JSONB':
      if (v === '') return null;
      try { return JSON.parse(v); } catch { throw new Error(`${table}.${col}: JSON không hợp lệ "${v.slice(0, 60)}"`); }
    case 'TEXT[]':
      return v === '' ? null : parsePgArray(v);
    default:
      // NUMERIC / INTEGER / UUID / DATE / TIMESTAMPTZ: gửi dạng chuỗi để
      // Postgres tự ép kiểu, giữ nguyên độ chính xác của số thập phân.
      return v === '' ? null : v;
  }
}

/** Đọc 1 bảng CSV và chuyển thành mảng object sẵn sàng gửi lên API. */
function loadTable(table, columnTypes, dir = DATASETS_DIR) {
  const file = path.join(dir, `${table}.csv`);
  if (!fs.existsSync(file)) return { headers: [], rows: [], missing: true };
  const parsed = parseCsv(fs.readFileSync(file, 'utf8'));
  if (parsed.length === 0) return { headers: [], rows: [] };
  const headers = parsed[0].map(c => c.v.trim());
  const types = columnTypes[table];
  if (!types) throw new Error(`Bảng "${table}" không có trong 01_schema.sql`);
  const unknown = headers.filter(h => !types[h]);
  if (unknown.length) throw new Error(`${table}: CSV có cột chưa khai báo trong 01_schema.sql: ${unknown.join(', ')}`);
  const rows = parsed.slice(1).map((cells, idx) => {
    if (cells.length !== headers.length) {
      throw new Error(`${table}.csv dòng dữ liệu ${idx + 1}: có ${cells.length} ô, header có ${headers.length} cột`);
    }
    const obj = {};
    headers.forEach((h, k) => { obj[h] = convertValue(cells[k], types[h], table, h); });
    return obj;
  });
  return { headers, rows };
}

// ---------------------------------------------------------------------------
// Gửi lên Supabase (PostgREST)
// ---------------------------------------------------------------------------
function makeClient(baseUrl, key) {
  const headers = {
    apikey: key,
    Authorization: `Bearer ${key}`,
    'Content-Type': 'application/json',
  };

  async function request(method, urlPath, body, extraHeaders = {}) {
    let lastErr;
    for (let attempt = 1; attempt <= 4; attempt++) {
      try {
        const res = await fetch(`${baseUrl}/rest/v1/${urlPath}`, {
          method,
          headers: { ...headers, ...extraHeaders },
          body: body === undefined ? undefined : JSON.stringify(body),
        });
        if (res.status >= 500 || res.status === 429) {
          lastErr = new Error(`HTTP ${res.status}: ${(await res.text()).slice(0, 300)}`);
        } else {
          return res;
        }
      } catch (e) {
        lastErr = e;
      }
      await new Promise(r => setTimeout(r, 1000 * attempt));
    }
    throw lastErr;
  }

  async function upsert(table, rows) {
    const res = await request('POST', `${encodeURIComponent(table)}?on_conflict=id`, rows, {
      Prefer: 'resolution=merge-duplicates,return=minimal',
    });
    if (!res.ok) {
      const text = await res.text();
      const err = new Error(`HTTP ${res.status}: ${text.slice(0, 500)}`);
      err.status = res.status;
      throw err;
    }
  }

  async function count(table) {
    const res = await request('HEAD', `${encodeURIComponent(table)}?select=id&limit=1`, undefined, { Prefer: 'count=exact' });
    const range = res.headers.get('content-range') || '';
    const n = Number(range.split('/')[1]);
    return Number.isFinite(n) ? n : null;
  }

  return { upsert, count };
}

function* batches(rows) {
  let batch = [];
  let bytes = 0;
  for (const r of rows) {
    const size = Buffer.byteLength(JSON.stringify(r));
    if (batch.length && (batch.length >= MAX_ROWS_PER_REQUEST || bytes + size > MAX_BYTES_PER_REQUEST)) {
      yield batch;
      batch = [];
      bytes = 0;
    }
    batch.push(r);
    bytes += size;
  }
  if (batch.length) yield batch;
}

async function importTable(client, table, rows) {
  let ok = 0;
  const failed = [];
  for (const batch of batches(rows)) {
    try {
      await client.upsert(table, batch);
      ok += batch.length;
    } catch (e) {
      // Sai khóa / thiếu bảng / thiếu cột: gửi lại từng dòng cũng vô ích, dừng luôn.
      if (e.status === 401 || e.status === 403 || e.status === 404 || /PGRST20[45]/.test(e.message)) throw e;
      // Lỗi dữ liệu (4xx): gửi lại từng dòng để tìm đúng dòng lỗi, các dòng khác vẫn vào.
      for (const row of batch) {
        try { await client.upsert(table, [row]); ok++; }
        catch (e2) { failed.push({ id: row.id, error: e2.message }); }
      }
    }
    process.stdout.write(`\r  ${table}: ${ok}/${rows.length}`);
  }
  process.stdout.write('\n');
  return { ok, failed };
}

// ---------------------------------------------------------------------------
function parseArgs(argv) {
  const args = { dryRun: false, only: null, url: process.env.SUPABASE_URL || DEFAULT_URL, key: process.env.SUPABASE_SERVICE_ROLE_KEY || '' };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--dry-run') args.dryRun = true;
    else if (a === '--only') args.only = argv[++i].split(',').map(s => s.trim()).filter(Boolean);
    else if (a === '--url') args.url = argv[++i];
    else if (a === '--key') args.key = argv[++i];
    else throw new Error(`Tham số không hợp lệ: ${a}`);
  }
  args.url = args.url.replace(/\/+$/, '');
  return args;
}

function checkKey(key) {
  if (!key) return 'Thiếu khóa. Đặt biến SUPABASE_SERVICE_ROLE_KEY hoặc dùng --key.';
  if (key.startsWith('sb_publishable_')) return 'Đây là publishable (anon) key - cần secret key (sb_secret_...) hoặc service_role key.';
  if (key.startsWith('eyJ')) {
    try {
      const payload = JSON.parse(Buffer.from(key.split('.')[1], 'base64url').toString('utf8'));
      if (payload.role !== 'service_role') return `Key JWT này có role "${payload.role}" - cần key service_role.`;
    } catch { /* để server tự báo lỗi */ }
  }
  return null;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  const columnTypes = loadColumnTypes(fs.readFileSync(SCHEMA_FILE, 'utf8'));
  const tables = args.only || TABLE_ORDER;
  const bad = tables.filter(t => !TABLE_ORDER.includes(t));
  if (bad.length) throw new Error(`Bảng không hợp lệ: ${bad.join(', ')}`);

  console.log(`Nguồn CSV : ${DATASETS_DIR}`);
  console.log(`Đích      : ${args.dryRun ? '(dry-run, không gửi dữ liệu)' : args.url}\n`);

  // Đọc & kiểm tra toàn bộ CSV trước khi gửi bất cứ thứ gì.
  const data = {};
  for (const t of tables) {
    data[t] = loadTable(t, columnTypes);
    const note = data[t].missing ? 'không có file' : data[t].rows.length === 0 ? 'trống, bỏ qua' : `${data[t].rows.length} dòng`;
    console.log(`  ${t.padEnd(24)} ${note}`);
  }
  console.log('');
  if (args.dryRun) { console.log('Dry-run OK: CSV đọc được và khớp với 01_schema.sql.'); return; }

  const keyProblem = checkKey(args.key);
  if (keyProblem) throw new Error(keyProblem);
  const client = makeClient(args.url, args.key);

  const summary = [];
  for (const t of tables) {
    const { rows } = data[t];
    if (!rows.length) continue;
    let result;
    try {
      result = await importTable(client, t, rows);
    } catch (e) {
      if (e.status === 404 || /PGRST20[45]/.test(e.message)) throw new Error(`Bảng "${t}" chưa có trên Supabase hoặc thiếu cột - hãy chạy 01_schema.sql trong SQL Editor trước. (${e.message})`);
      if (e.status === 401 || e.status === 403) throw new Error(`Supabase từ chối khóa (${e.message}). Kiểm tra lại secret/service_role key và URL project.`);
      throw e;
    }
    summary.push({ table: t, csv: rows.length, ...result });
  }

  console.log('\nKiểm tra số dòng trên Supabase:');
  let allGood = true;
  for (const s of summary) {
    s.db = await client.count(s.table);
    const okMark = s.failed.length === 0 && s.db !== null && s.db >= s.csv;
    if (!okMark) allGood = false;
    console.log(`  ${okMark ? 'OK ' : '!! '} ${s.table.padEnd(24)} CSV=${String(s.csv).padEnd(6)} đã gửi=${String(s.ok).padEnd(6)} trên DB=${s.db}`);
    for (const f of s.failed.slice(0, 5)) console.log(`        lỗi id=${f.id}: ${f.error}`);
    if (s.failed.length > 5) console.log(`        ... và ${s.failed.length - 5} dòng lỗi khác`);
  }
  console.log(allGood ? '\nHoàn tất: toàn bộ dữ liệu CSV đã lên Supabase.' : '\nCó bảng chưa đủ dữ liệu - xem các dòng đánh dấu !! ở trên.');
  if (!allGood) process.exitCode = 1;
}

if (require.main === module) {
  main().catch(e => { console.error(`\nLỖI: ${e.message}`); process.exit(1); });
}

module.exports = { loadColumnTypes, parseCsv, parsePgArray, loadTable, TABLE_ORDER };
