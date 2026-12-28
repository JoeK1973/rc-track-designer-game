// Shared replays: the files are in R2, the list of them in D1. Everyone who
// asks has to be signed in to RC Track Designer (a Firebase ID token), and the
// limits in wrangler.jsonc keep it all within what Cloudflare gives free.
//
//   GET    /replays?track=&class=&mine=1&after=   the list, newest first, and how much you've used
//   GET    /replays?course=&class=               other players' on that very layout, the quickest lap first
//   POST   /replays      the file, with what it is in X-Replay (base64 JSON)
//   GET    /replays/:id  the file
//   DELETE /replays/:id  yours, or anyone's for an administrator
const PAGE = 30;
const HOUR = 3600_000;

class Refused extends Error {
  constructor(status, why) {
    super(why);
    this.status = status;
  }
}

export default {
  async fetch(request, env) {
    try {
      return await answer(request, env);
    } catch (e) {
      if (e instanceof Refused) return Response.json({ error: e.message }, { status: e.status });
      console.error(e.stack || String(e));
      return Response.json({ error: "Something went wrong with shared replays. Try again later." }, { status: 500 });
    }
  },
};

async function answer(request, env) {
  const url = new URL(request.url);
  const [first, id, more] = url.pathname.split("/").filter(Boolean);
  if (first !== "replays" || more !== undefined) throw new Refused(404, "There's nothing here.");
  const token = (request.headers.get("Authorization") || "").replace(/^Bearer /, "");
  const uid = await whoIs(token, env);
  if (id === undefined && request.method === "GET") return list(url.searchParams, uid, env);
  if (id === undefined && request.method === "POST") return share(request, uid, token, env);
  if (id !== undefined && !/^[0-9a-f-]{36}$/.test(id)) throw new Refused(404, "That replay isn't shared any more.");
  if (id !== undefined && request.method === "GET") return fetchOne(id, env);
  if (id !== undefined && request.method === "DELETE") return remove(id, uid, token, env);
  throw new Refused(405, "That can't be done.");
}

// --- Who's asking -----------------------------------------------------------

const bytesOf = (text) => Uint8Array.from(atob(text.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const readJson = (text) => JSON.parse(new TextDecoder().decode(bytesOf(text)));

let keys = {}; // Google's public keys, by their ids
let keysUntil = 0;
let keysAsked = 0;

async function keyFor(kid, env) {
  const now = Date.now();
  // (one that isn't there may be new: but a made-up one mustn't have us ask every time)
  if (now > keysUntil || (!keys[kid] && now > keysAsked + 60_000)) {
    keysAsked = now;
    const r = await fetch(env.KEYS_URL);
    if (!r.ok) throw new Error(`Google's keys: ${r.status}`);
    const got = {};
    for (const k of (await r.json()).keys) {
      got[k.kid] = await crypto.subtle.importKey("jwk", k, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["verify"]);
    }
    keys = got;
    const age = /max-age=(\d+)/.exec(r.headers.get("Cache-Control") || "");
    keysUntil = now + (age ? Math.min(+age[1], 86400) : 3600) * 1000;
  }
  return Object.hasOwn(keys, kid) ? keys[kid] : null;
}

// The player's id, from a token Firebase signed for this project.
// https://firebase.google.com/docs/auth/admin/verify-id-tokens
async function whoIs(token, env) {
  const no = new Refused(401, "Sign in to use shared replays.");
  const parts = token.split(".");
  if (parts.length !== 3 || token.length > 4096) throw no;
  let head, body, signature;
  try {
    [head, body, signature] = [readJson(parts[0]), readJson(parts[1]), bytesOf(parts[2])];
  } catch {
    throw no;
  }
  if (head?.alg !== "RS256" || typeof head.kid !== "string") throw no;
  const key = await keyFor(head.kid, env);
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  if (!key || !(await crypto.subtle.verify("RSASSA-PKCS1-v1_5", key, signature, signed))) throw no;
  const now = Date.now() / 1000;
  const good = body.aud === env.PROJECT && body.iss === `https://securetoken.google.com/${env.PROJECT}` && body.exp > now && body.iat < now + 300 &&
    typeof body.sub === "string" && body.sub !== "" && body.sub !== "*" && body.sub.length <= 128;
  if (!good) throw no;
  return body.sub;
}

// {name, admin} from their profile, read as they would (the database's own rules apply).
async function profile(uid, token, env) {
  const r = await fetch(env.PROFILES_URL + encodeURIComponent(uid), { headers: { Authorization: `Bearer ${token}` } });
  if (r.status === 404) return { name: "", admin: false };
  if (!r.ok) throw new Error(`Profile: ${r.status}`);
  const f = (await r.json()).fields || {};
  return { name: tidy(f.username?.stringValue, 24), admin: f.role?.stringValue === "admin" };
}

// --- The list ---------------------------------------------------------------

const SHOWN = "id, owner, created, bytes, driven, what, title, track, class, seconds, cars, best, setup, test, version";

async function list(q, uid, env) {
  const where = ["ready = 1"];
  const values = [];
  const add = (sql, ...v) => { where.push(sql); values.push(...v); };
  if (q.get("track")) add("track = ?", q.get("track"));
  if (q.get("class")) add("class = ?", q.get("class"));
  if (q.get("mine")) add("uid = ?", uid);
  if (q.get("course")) return quickest(q.get("course"), q.get("class") || "", uid, env);
  const after = /^(\d{1,15})_([0-9a-f-]{36})$/.exec(q.get("after") || "");
  if (after) add("(created < ? OR (created = ? AND id < ?))", +after[1], +after[1], after[2]);
  const [found, used] = await env.DB.batch([
    env.DB.prepare(`SELECT ${SHOWN}, uid = ? AS mine FROM replays WHERE ${where.join(" AND ")} ORDER BY created DESC, id DESC LIMIT ${PAGE + 1}`).bind(uid, ...values),
    env.DB.prepare("SELECT bytes FROM used WHERE who = ?").bind(uid),
  ]);
  const replays = found.results.slice(0, PAGE);
  const last = replays[replays.length - 1];
  return Response.json({
    replays, next: found.results.length > PAGE ? `${last.created}_${last.id}` : "",
    used: used.results[0]?.bytes ?? 0, most: +env.MOST_EACH, most_one: +env.MOST_ONE,
  });
}

// To compare a lap with.
async function quickest(course, cls, uid, env) {
  const found = await env.DB.prepare(`SELECT ${SHOWN}, 0 AS mine FROM replays
    WHERE course = ? AND class = ? AND best IS NOT NULL AND ready = 1 AND uid != ? ORDER BY best, created LIMIT ${PAGE}`).bind(course, cls, uid).all();
  return Response.json({ replays: found.results, next: "", used: 0, most: +env.MOST_EACH, most_one: +env.MOST_ONE });
}

// --- Sharing one ------------------------------------------------------------

function tidy(v, most) {
  // (no control characters, nor ones that turn the writing round)
  return typeof v === "string" ? v.replace(/[\u0000-\u001f\u007f-\u009f\u200e\u200f\u202a-\u202e\u2066-\u2069]/g, "").trim().slice(0, most) : "";
}

function described(header) {
  let d;
  try {
    d = readJson(header || "");
  } catch {
    d = null;
  }
  const bad = new Refused(400, "That replay couldn't be read.");
  if (!d || typeof d !== "object") throw bad;
  const number = (v, least, most) => {
    if (typeof v !== "number" || !(v >= least && v <= most)) throw bad;
    return v;
  };
  const word = (v) => {
    if (typeof v !== "string" || !/^[a-z0-9_-]{1,40}$/.test(v)) throw bad;
    return v;
  };
  return {
    replay: word(d.replay), driven: Math.round(number(d.driven, 0, 1e14)), what: tidy(d.what, 60), title: tidy(d.title, 90),
    course: d.course == null ? "" : word(d.course), track: word(d.track), class: word(d.class), seconds: number(d.seconds, 0, 86400), cars: Math.round(number(d.cars, 1, 40)),
    best: d.best == null ? null : number(d.best, 0.1, 86400), setup: d.setup ? 1 : 0, test: d.test ? 1 : 0, version: tidy(d.version, 30),
  };
}

const mb = (bytes) => `${Math.round(bytes / 1e5) / 10} MB`;

async function share(request, uid, token, env) {
  const d = described(request.headers.get("X-Replay"));
  const bytes = Number(request.headers.get("Content-Length") || 0);
  if (!(bytes > 0)) throw new Refused(411, "That replay couldn't be read.");
  if (bytes > +env.MOST_ONE) throw new Refused(413, `That replay is ${mb(bytes)}. The most for one is ${mb(+env.MOST_ONE)}.`);
  await clearUnfinished(env);

  const now = Date.now();
  const day = Math.floor(now / (24 * HOUR));
  const { name } = await profile(uid, token, env);
  const id = crypto.randomUUID();
  // Its room is taken first, in one step, so that two at once can't both have the last of it.
  const [, put] = await env.DB.batch([
    env.DB.prepare("DELETE FROM sent WHERE day < ?").bind(day - 1),
    env.DB.prepare(`INSERT INTO replays (id, uid, owner, replay, created, bytes, driven, what, title, track, class, seconds, cars, best, setup, test, version, course)
      SELECT ?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12, ?13, ?14, ?15, ?16, ?17, ?22
      WHERE (SELECT bytes FROM used WHERE who = '*') + ?6 <= ?18 AND coalesce((SELECT bytes FROM used WHERE who = ?2), 0) + ?6 <= ?19
        AND coalesce((SELECT n FROM sent WHERE uid = ?2 AND day = ?20), 0) < ?21
      ON CONFLICT (uid, replay) DO NOTHING`)
      .bind(id, uid, name || "A driver", d.replay, now, bytes, d.driven, d.what, d.title, d.track, d.class, d.seconds, d.cars, d.best, d.setup, d.test, d.version,
        +env.MOST_IN_ALL, +env.MOST_EACH, day, +env.MOST_A_DAY, d.course),
  ]);
  if (!put.meta.changes) throw await whyNot(uid, d.replay, bytes, day, env);

  try {
    const file = await request.arrayBuffer();
    const start = new Uint8Array(file, 0, Math.min(4, file.byteLength));
    // ("GCPF": how the game's compressed files begin)
    if (file.byteLength !== bytes || String.fromCharCode(...start) !== "GCPF") throw new Refused(400, "That replay couldn't be read.");
    await env.FILES.put(id, file, { httpMetadata: { contentType: "application/octet-stream" } });
    await env.DB.prepare("UPDATE replays SET ready = 1 WHERE id = ?").bind(id).run();
  } catch (e) {
    await drop(id, env);
    throw e;
  }
  return Response.json({ id });
}

async function whyNot(uid, replay, bytes, day, env) {
  if (await env.DB.prepare("SELECT 1 FROM replays WHERE uid = ? AND replay = ?").bind(uid, replay).first()) {
    return new Refused(409, "You've already shared that one.");
  }
  const today = (await env.DB.prepare("SELECT n FROM sent WHERE uid = ? AND day = ?").bind(uid, day).first("n")) ?? 0;
  if (today >= +env.MOST_A_DAY) return new Refused(429, `You can share ${env.MOST_A_DAY} replays a day. Try again tomorrow.`);
  const used = (await env.DB.prepare("SELECT bytes FROM used WHERE who = ?").bind(uid).first("bytes")) ?? 0;
  if (used + bytes > +env.MOST_EACH) {
    return new Refused(507, `There isn't room for it: you've used ${mb(used)} of your ${mb(+env.MOST_EACH)}. Delete one of your shared replays first.`);
  }
  return new Refused(507, "Shared replays are full for now. Try again later.");
}

// --- One of them ------------------------------------------------------------

async function fetchOne(id, env) {
  const there = await env.DB.prepare("SELECT 1 FROM replays WHERE id = ? AND ready = 1").bind(id).first();
  const file = there && (await env.FILES.get(id));
  if (!file) throw new Refused(404, "That replay isn't shared any more.");
  return new Response(file.body, { headers: { "Content-Type": "application/octet-stream", "Content-Length": String(file.size), "Cache-Control": "private, no-store" } });
}

async function remove(id, uid, token, env) {
  const r = await env.DB.prepare("SELECT uid FROM replays WHERE id = ?").bind(id).first();
  if (!r) throw new Refused(404, "That replay isn't shared any more.");
  if (r.uid !== uid && !(await profile(uid, token, env)).admin) throw new Refused(403, "Only its owner can delete that one.");
  await drop(id, env);
  return Response.json({ id });
}

// The file first: if that fails it's still on the list, and still counted.
async function drop(id, env) {
  await env.FILES.delete(id);
  await env.DB.prepare("DELETE FROM replays WHERE id = ?").bind(id).run();
}

// Ones whose file never came (the player's connection went, say).
async function clearUnfinished(env) {
  const old = await env.DB.prepare("SELECT id FROM replays WHERE ready = 0 AND created < ? LIMIT 5").bind(Date.now() - HOUR).all();
  for (const r of old.results) await drop(r.id, env);
}
