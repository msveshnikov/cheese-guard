// Cheese Guard leaderboard + achievements server (same design as the Balls server, maxims.top/balls-api).
//
// Plain HTTP + JSON, no dependencies (node:http, node:sqlite). nginx proxies https://maxims.top/cheese-api/ to it.
//   PORT=8095 HOST=127.0.0.1 node server.js
//
// A player is a secret device key (made here on the first hello) + a unique display name. Every finished run
// (the cheese was eaten) is one score row; leaderboards show each player's best run for a period
// (day / week / all). Achievements are a set of ids per player; the server counts how many players have each
// one, so the game can show how rare it is. Countries come from nginx GeoIP2 headers; IPs are never stored.

const crypto = require('crypto');
const fs = require('fs');
const http = require('http');
const path = require('path');
const { DatabaseSync } = require('node:sqlite');

const PORT = Number(process.env.PORT) || 8095;
const HOST = process.env.HOST || '127.0.0.1';
const DATA = process.env.DATA_DIR || path.join(__dirname, 'data');
fs.mkdirSync(DATA, { recursive: true });

const MAX_BODY = 16 * 1024;
const TOP_N = 50;

// ------------------------------------------------------------------ storage
const db = new DatabaseSync(path.join(DATA, 'cheese.sqlite'));
db.exec('PRAGMA journal_mode = WAL');
db.exec(`CREATE TABLE IF NOT EXISTS players (
  id INTEGER PRIMARY KEY AUTOINCREMENT, key TEXT NOT NULL UNIQUE, name TEXT NOT NULL, name_lc TEXT NOT NULL UNIQUE,
  country TEXT NOT NULL DEFAULT '', platform TEXT NOT NULL DEFAULT '', version TEXT NOT NULL DEFAULT '',
  lang TEXT NOT NULL DEFAULT '', ach TEXT NOT NULL DEFAULT '[]', games INTEGER NOT NULL DEFAULT 0,
  created INTEGER NOT NULL, seen INTEGER NOT NULL)`);
db.exec(`CREATE TABLE IF NOT EXISTS scores (
  id INTEGER PRIMARY KEY AUTOINCREMENT, player INTEGER NOT NULL, score INTEGER NOT NULL, wave INTEGER NOT NULL,
  kills INTEGER NOT NULL, revives INTEGER NOT NULL, secs INTEGER NOT NULL, ts INTEGER NOT NULL)`);
db.exec('CREATE INDEX IF NOT EXISTS scores_score ON scores (score DESC)');
db.exec('CREATE INDEX IF NOT EXISTS scores_ts ON scores (ts)');
db.exec('CREATE INDEX IF NOT EXISTS scores_player ON scores (player)');

const q = {
  byKey: db.prepare('SELECT * FROM players WHERE key = ?'),
  byNameLc: db.prepare('SELECT id FROM players WHERE name_lc = ?'),
  create: db.prepare(`INSERT INTO players (key, name, name_lc, country, platform, version, lang, created, seen)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)`),
  seen: db.prepare('UPDATE players SET seen = ?, country = ?, platform = ?, version = ?, lang = ? WHERE id = ?'),
  rename: db.prepare('UPDATE players SET name = ?, name_lc = ? WHERE id = ?'),
  setAch: db.prepare('UPDATE players SET ach = ? WHERE id = ?'),
  games: db.prepare('UPDATE players SET games = games + 1, seen = ? WHERE id = ?'),
  addScore: db.prepare(`INSERT INTO scores (player, score, wave, kills, revives, secs, ts) VALUES (?, ?, ?, ?, ?, ?, ?)`),
  players: db.prepare('SELECT COUNT(*) AS n FROM players'),
  allAch: db.prepare("SELECT ach FROM players WHERE ach != '[]'"),
};

// Best run per player in a period (the wave shown is the one of that best run).
function bestRows(since) {
  return db.prepare(`SELECT p.id AS pid, p.name AS name, p.country AS country, s.score AS score, s.wave AS wave
    FROM scores s JOIN players p ON p.id = s.player
    WHERE s.ts > ? AND s.id = (SELECT s2.id FROM scores s2 WHERE s2.player = s.player AND s2.ts > ?
      ORDER BY s2.score DESC, s2.ts ASC LIMIT 1)
    ORDER BY s.score DESC, s.ts ASC LIMIT ${TOP_N}`).all(since, since);
}
function myBest(since, pid) {
  return db.prepare('SELECT score, wave FROM scores WHERE player = ? AND ts > ? ORDER BY score DESC LIMIT 1').get(pid, since) || null;
}
function rankOf(since, score) {
  const r = db.prepare(`SELECT COUNT(*) AS n FROM (SELECT MAX(score) AS b FROM scores WHERE ts > ? GROUP BY player)
    WHERE b > ?`).get(since, score);
  return r.n + 1;
}
function countPlayers(since) {
  return db.prepare('SELECT COUNT(DISTINCT player) AS n FROM scores WHERE ts > ?').get(since).n;
}
function since(per) {
  const now = Date.now();
  if (per === 'day') return now - 86_400_000;
  if (per === 'week') return now - 7 * 86_400_000;
  return 0;
}

// ------------------------------------------------------------------ helpers
function header(req, name) {
  const v = req.headers[name];
  return String(Array.isArray(v) ? v[0] : v || '').trim();
}
function clip(s, n) {
  return String(s == null ? '' : s).slice(0, n);
}
function int(v, lo, hi) {
  const n = Math.floor(Number(v));
  if (!Number.isFinite(n)) return null;
  return n < lo || n > hi ? null : n;
}

const ADJ_EN = ['Swift', 'Lucky', 'Clever', 'Brave', 'Mighty', 'Sneaky', 'Jolly', 'Hungry', 'Sleepy', 'Fluffy',
  'Golden', 'Rapid', 'Witty', 'Calm', 'Royal', 'Crafty', 'Bold', 'Sunny', 'Grumpy', 'Tiny'];
const NOUN_EN = ['Cheddar', 'Brie', 'Gouda', 'Slipper', 'Kitten', 'Tomcat', 'Whisker', 'Hamster', 'Teapot', 'Crumb',
  'Muffin', 'Pancake', 'Badger', 'Otter', 'Fox', 'Owl', 'Hedgehog', 'Biscuit', 'Pretzel', 'Waffle'];
const ADJ_RU = ['Быстрый', 'Везучий', 'Хитрый', 'Храбрый', 'Могучий', 'Ловкий', 'Весёлый', 'Голодный', 'Сонный',
  'Пушистый', 'Золотой', 'Мудрый', 'Спокойный', 'Королевский', 'Смелый', 'Солнечный', 'Ворчливый', 'Шустрый'];
const NOUN_RU = ['Сырок', 'Тапок', 'Котёнок', 'Кот', 'Чайник', 'Пряник', 'Бублик', 'Ёжик', 'Хомяк', 'Енот', 'Лис',
  'Филин', 'Гауда', 'Ватрушка', 'Плюшка', 'Мышеловка', 'Кошка', 'Барсук'];
function randomName(lang) {
  const ru = lang === 'ru';
  const a = ru ? ADJ_RU : ADJ_EN;
  const n = ru ? NOUN_RU : NOUN_EN;
  for (let i = 0; i < 50; i++) {
    let adj = a[crypto.randomInt(a.length)];
    const noun = n[crypto.randomInt(n.length)];
    // Russian adjectives agree with the noun's gender: the feminine nouns here end in -а / -ь
    if (ru && /(а|ь)$/.test(noun)) adj = adj.replace(/(ый|ий|ой)$/, 'ая');
    const name = `${adj}${ru ? ' ' : ''}${noun}${crypto.randomInt(10, 100)}`;
    if (!q.byNameLc.get(name.toLowerCase())) return name;
  }
  return `Player${crypto.randomInt(100000, 1000000)}`;
}

function cleanName(s) {
  s = String(s || '').replace(/[\u0000-\u001f\u007f<>]/g, '').replace(/\s+/g, ' ').trim();
  if (s.length < 2 || s.length > 18) return null;
  if (!/^[\p{L}\p{N} _.\-]+$/u.test(s)) return null;
  return s;
}

function platform(os, ua) {
  os = clip(os, 16);
  if (os && os.toLowerCase() !== 'web') return os;
  if (/Android/i.test(ua)) return 'Web/Android';
  if (/iPhone|iPad|iPod/i.test(ua)) return 'Web/iOS';
  if (/Macintosh/i.test(ua)) return 'Web/Mac';
  if (/Windows/i.test(ua)) return 'Web/Windows';
  if (/Linux|CrOS/i.test(ua)) return 'Web/Linux';
  return os ? 'Web' : '?';
}

// Rough plausibility. A wave has at most 70 mice + kings; the richest mouse is worth 250 (king) and a combo
// multiplies by the number squashed at once; the wave bonus is cheese% × wave.
function plausible(score, wave, kills) {
  if (wave < 1) return score === 0;
  if (score > wave * (15000 + 600 * wave) + 1000) return false;
  if (kills > wave * 80 + 20) return false;
  return true;
}

// tiny per-IP limiter: 120 requests a minute
const hits = new Map();
setInterval(() => hits.clear(), 60_000);
function limited(ip) {
  const n = (hits.get(ip) || 0) + 1;
  hits.set(ip, n);
  return n > 120;
}

// achievement rarity, recomputed at most once a minute
let achCache = { t: 0, data: null };
function achStats() {
  if (achCache.data && Date.now() - achCache.t < 60_000) return achCache.data;
  const counts = {};
  for (const r of q.allAch.all()) {
    try {
      for (const id of JSON.parse(r.ach)) counts[id] = (counts[id] || 0) + 1;
    } catch { /* ignore */ }
  }
  achCache = { t: Date.now(), data: { players: q.players.get().n, counts } };
  return achCache.data;
}

// ------------------------------------------------------------------ handlers
function playerOut(p) {
  let ach = [];
  try { ach = JSON.parse(p.ach); } catch { ach = []; }
  const b = myBest(0, p.id);
  return { key: p.key, name: p.name, ach, best: b ? b.score : 0 };
}

function hello(body, ctx) {
  const now = Date.now();
  const lang = clip(body.lang, 5);
  let p = body.key ? q.byKey.get(clip(body.key, 64)) : null;
  if (!p) {
    const key = crypto.randomBytes(18).toString('base64url');
    let name = cleanName(body.name);
    if (!name || q.byNameLc.get(name.toLowerCase())) name = randomName(lang);
    q.create.run(key, name, name.toLowerCase(), ctx.country, ctx.platform, clip(body.version, 16), lang, now, now);
    p = q.byKey.get(key);
    console.log(`new player ${p.id} "${name}" ${ctx.country} ${ctx.platform}`);
  } else {
    q.seen.run(now, ctx.country || p.country, ctx.platform, clip(body.version, 16), lang, p.id);
  }
  return { ok: true, ...playerOut(p) };
}

function rename(body) {
  const p = q.byKey.get(clip(body.key, 64));
  if (!p) return { ok: false, error: 'unknown' };
  const name = cleanName(body.name);
  if (!name) return { ok: false, error: 'invalid' };
  const other = q.byNameLc.get(name.toLowerCase());
  if (other && other.id !== p.id) return { ok: false, error: 'taken' };
  q.rename.run(name, name.toLowerCase(), p.id);
  return { ok: true, name };
}

function mergeAch(p, ids) {
  let have = [];
  try { have = JSON.parse(p.ach); } catch { have = []; }
  const set = new Set(have);
  for (const id of Array.isArray(ids) ? ids.slice(0, 200) : []) {
    if (typeof id === 'string' && /^[a-z0-9_]{1,32}$/.test(id)) set.add(id);
  }
  const out = [...set].sort();
  q.setAch.run(JSON.stringify(out), p.id);
  achCache.t = 0;
  return out;
}

function score(body) {
  const p = q.byKey.get(clip(body.key, 64));
  if (!p) return { ok: false, error: 'unknown' };
  const sc = int(body.score, 0, 1_000_000_000);
  const wave = int(body.wave, 0, 100_000);
  const kills = int(body.kills, 0, 100_000_000);
  const revives = int(body.revives, 0, 100_000) || 0;
  const secs = int(body.secs, 0, 365 * 86400) || 0;
  if (sc == null || wave == null || kills == null) return { ok: false, error: 'invalid' };
  if (!plausible(sc, wave, kills)) {
    console.log(`rejected score ${sc} wave ${wave} kills ${kills} from ${p.id} "${p.name}"`);
    return { ok: false, error: 'implausible' };
  }
  const now = Date.now();
  if (sc > 0) q.addScore.run(p.id, sc, wave, kills, revives, secs, now);
  // mid-run updates (after each cleared wave) are sent with final=false and are not games played
  if (body.final !== false) q.games.run(now, p.id);
  if (body.ach) mergeAch(q.byKey.get(p.key), body.ach);
  const out = { ok: true };
  for (const per of ['day', 'week', 'all']) {
    const t = since(per);
    const best = myBest(t, p.id);
    out[per] = best == null ? null : { best: best.score, rank: rankOf(t, best.score), total: countPlayers(t) };
  }
  console.log(`score ${sc} (wave ${wave}, ${revives} revives) by ${p.id} "${p.name}"`);
  return out;
}

function top(params) {
  const per = ['day', 'week', 'all'].includes(params.get('period')) ? params.get('period') : 'all';
  const t = since(per);
  const out = { ok: true, period: per, total: countPlayers(t), rows: [] };
  const key = params.get('key');
  const p = key ? q.byKey.get(clip(key, 64)) : null;
  bestRows(t).forEach((r, i) => {
    const row = { rank: i + 1, name: r.name, score: r.score, wave: r.wave, country: r.country };
    if (p && r.pid === p.id) row.me = true;
    out.rows.push(row);
  });
  if (p) {
    const best = myBest(t, p.id);
    if (best != null) out.me = { name: p.name, score: best.score, wave: best.wave, rank: rankOf(t, best.score) };
  }
  return out;
}

function ach(body) {
  const p = q.byKey.get(clip(body.key, 64));
  if (!p) return { ok: false, error: 'unknown' };
  const have = mergeAch(p, body.ids);
  return { ok: true, ach: have, stats: achStats() };
}

// ------------------------------------------------------------------ http
function send(res, code, obj) {
  res.writeHead(code, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    'Access-Control-Allow-Headers': 'Content-Type',
  });
  res.end(JSON.stringify(obj));
}

const server = http.createServer((req, res) => {
  const url = new URL(req.url, 'http://x');
  const route = url.pathname.replace(/^\/cheese-api/, '').replace(/\/+$/, '') || '/';
  const ip = header(req, 'x-real-ip') || req.socket.remoteAddress || '';
  if (req.method === 'OPTIONS') return send(res, 204, {});
  if (limited(ip)) return send(res, 429, { ok: false, error: 'slow down' });
  const ctx = { country: clip(header(req, 'x-country-code'), 2).toUpperCase(), platform: '' };
  const done = (body) => {
    try {
      ctx.platform = platform(body.os, header(req, 'user-agent'));
      let out;
      if (req.method === 'GET' && route === '/top') out = top(url.searchParams);
      else if (req.method === 'GET' && route === '/achstats') out = { ok: true, stats: achStats() };
      else if (req.method === 'GET' && route === '/health') out = { ok: true, players: q.players.get().n };
      else if (req.method === 'POST' && route === '/hello') out = hello(body, ctx);
      else if (req.method === 'POST' && route === '/name') out = rename(body);
      else if (req.method === 'POST' && route === '/score') out = score(body);
      else if (req.method === 'POST' && route === '/ach') out = ach(body);
      else return send(res, 404, { ok: false, error: 'not found' });
      send(res, 200, out);
    } catch (e) {
      console.error(`${route}: ${e.stack || e}`);
      send(res, 500, { ok: false, error: 'server' });
    }
  };
  if (req.method !== 'POST') return done({});
  let size = 0;
  const chunks = [];
  req.on('data', (c) => {
    size += c.length;
    if (size > MAX_BODY) { send(res, 413, { ok: false, error: 'too big' }); req.destroy(); return; }
    chunks.push(c);
  });
  req.on('end', () => {
    if (size > MAX_BODY) return;
    let body = {};
    try { body = JSON.parse(Buffer.concat(chunks).toString('utf8') || '{}'); } catch { return send(res, 400, { ok: false, error: 'json' }); }
    if (!body || typeof body !== 'object') body = {};
    done(body);
  });
});

server.listen(PORT, HOST, () => console.log(`cheese server on http://${HOST}:${PORT}`));
