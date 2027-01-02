// Tries the shared replays with pretend storage and players: npm test
import { start, token, PROJECT } from "./pretend.mjs";

let failures = 0;
const check = (what, ok, detail = "") => {
  if (!ok) failures++;
  console.log(`${ok ? "ok    " : "FAIL  "}${what}${ok ? "" : "   " + JSON.stringify(detail)}`);
};
const file = (size, first = "GCPF") => { const b = Buffer.alloc(size, 7); b.write(first); return b; };
const about = (replay, more = {}) => ({ replay, driven: 1798459743905, what: "Race · 3 laps", title: "Café: Østre", track: "cotswold", class: "club", seconds: 61.5, cars: 6, best: 22.03,
  setup: true, test: false, version: "0.58.0", ...more });

// Small limits, so they can all be reached.
const s = await start(8791, { MOST_ONE: 5000, MOST_EACH: 10000, MOST_IN_ALL: 18000, MOST_A_DAY: 8, SETUPS_EACH: 3, SETUPS_IN_ALL: 5, SETUPS_A_DAY: 7, REPORTS_A_DAY: 4, REPORTS_IN_ALL: 105 });
async function ask(who, method, path, { body, d, auth, headers = {} } = {}) {
  const r = await fetch(s.url + path, { method, body, headers: { Authorization: `Bearer ${auth ?? token(who)}`,
    ...(d ? { "X-Replay": Buffer.from(typeof d === "string" ? d : JSON.stringify(d)).toString("base64") } : {}), ...headers } });
  const raw = Buffer.from(await r.arrayBuffer());
  let data = null;
  try { data = JSON.parse(raw); } catch {}
  return { code: r.status, data, raw };
}
const share = (who, replay, size, more) => ask(who, "POST", "/replays", { body: file(size), d: about(replay, more) });

try {
  // Who's asking.
  const now = Math.floor(Date.now() / 1000);
  for (const [what, auth] of [
    ["no token", ""], ["rubbish", "a.b.c"], ["signed by somebody else", token("ann", { wrongKey: true })],
    ["another project's", token("ann", { claims: { aud: "x", iss: "https://securetoken.google.com/x" } })],
    ["another issuer's", token("ann", { claims: { iss: "https://accounts.google.com" } })],
    ["out of date", token("ann", { claims: { exp: now - 5 } })], ["not signed", token("ann", { head: { alg: "none" } })],
    ["an unknown key", token("ann", { head: { kid: "zz" } })], ["the key 'constructor'", token("ann", { head: { kid: "constructor" } })], ["nobody", token("")], ["everybody ('*')", token("*")],
  ]) check(`refused: ${what}`, (await ask("", "GET", "/replays", { auth })).code === 401);
  const good = token("ann").split(".");
  const changed = [good[0], Buffer.from(JSON.stringify({ iss: `https://securetoken.google.com/${PROJECT}`, aud: PROJECT, sub: "boss", iat: now, exp: now + 3000 })).toString("base64url"), good[2]].join(".");
  check("refused: somebody else's name put in", (await ask("", "GET", "/replays", { auth: changed })).code === 401);

  let r = await ask("ann", "GET", "/replays");
  check("an empty list", r.code === 200 && r.data.replays.length === 0 && r.data.used === 0 && r.data.most === 10000, r.data);

  // Sharing, the list, and getting it back.
  r = await share("ann", "r1", 4000);
  const first = r.data.id;
  check("shared", r.code === 200 && first, r);
  r = await ask("bob", "GET", "/replays");
  const e = r.data.replays[0];
  check("others see it, with her name from her profile", e.owner === "Ann" && e.mine === 0 && e.title === "Café: Østre" && e.best === 22.03 && e.cars === 6 && !("uid" in e), e);
  check("she sees it as hers", (await ask("ann", "GET", "/replays")).data.replays[0].mine === 1);
  r = await ask("bob", "GET", `/replays/${first}`);
  check("the file comes back the same", r.code === 200 && r.raw.equals(file(4000)), r.raw.length);
  r = await share("ann", "r1", 4000);
  check("not twice", r.code === 409 && (await ask("ann", "GET", "/replays")).data.used === 4000, r);

  // Things that aren't replays.
  check("not one of the game's files", (await ask("ann", "POST", "/replays", { body: file(100, "<htm"), d: about("x1") })).code === 400);
  check("no description", (await ask("ann", "POST", "/replays", { body: file(100) })).code === 400);
  check("a bad description", (await ask("ann", "POST", "/replays", { body: file(100), d: "{" })).code === 400);
  check("a bad track", (await ask("ann", "POST", "/replays", { body: file(100), d: about("x2", { track: "../a" }) })).code === 400);
  check("a bad length", (await ask("ann", "POST", "/replays", { body: file(100), d: about("x3", { seconds: "1" }) })).code === 400);
  check("nothing of those is counted", (await ask("ann", "GET", "/replays")).data.used === 4000);
  check("a missing one", (await ask("ann", "GET", "/replays/00000000-0000-0000-0000-000000000000")).code === 404);
  check("an odd address", (await ask("ann", "GET", "/replays/..%2f..")).code === 404 && (await ask("ann", "PUT", `/replays/${first}`, { body: "x" })).code === 405);

  // The limits.
  r = await share("ann", "big", 5001);
  check("one that's too big", r.code === 413 && /MB/.test(r.data.error), r);
  const both = await Promise.all([share("ann", "r2", 4000), share("ann", "r3", 4000)]);
  check("two at once for the last of her room: one gets it", both.map((x) => x.code).sort().join() === "200,507", both);
  check("and it says why", /Delete one of your shared/.test(both.find((x) => x.code === 507).data.error));
  check("what she's used", (await ask("ann", "GET", "/replays")).data.used === 8000);
  await share("bob", "b1", 5000);
  r = await share("bob", "b2", 5000);
  check("18000 in all", r.code === 200, r);
  r = await share("cat", "c1", 100);
  check("full for everyone", r.code === 507 && /full for now/.test(r.data.error), r);

  // Deleting.
  check("not somebody else's", (await ask("bob", "DELETE", `/replays/${first}`)).code === 403);
  check("her own", (await ask("ann", "DELETE", `/replays/${first}`)).code === 200);
  check("it's gone", (await ask("bob", "GET", `/replays/${first}`)).code === 404 && (await ask("ann", "GET", "/replays")).data.used === 4000);
  check("there's room again", (await share("cat", "c1", 100, { track: "indoor", class: "f1" })).code === 200);
  const bobs = (await ask("bob", "GET", "/replays?mine=1")).data.replays;
  check("only his", bobs.length === 2 && bobs.every((x) => x.mine === 1));
  check("an administrator can delete any", (await ask("boss", "DELETE", `/replays/${bobs[0].id}`)).code === 200);
  check("a track's", (await ask("bob", "GET", "/replays?track=indoor")).data.replays.length === 1);
  check("a class's", (await ask("bob", "GET", "/replays?class=club")).data.replays.length === 2);

  // To compare with: the same layout and class, others' only, the quickest first.
  await ask("boss", "DELETE", `/replays/${(await ask("bob", "GET", "/replays?mine=1")).data.replays[0].id}`);
  for (const [who, name, best, more] of [["bob", "q1", 9.5, {}], ["bob", "q2", 9.1, {}], ["ann", "q3", 9.0, {}], ["bob", "q4", null, {}], ["bob", "q5", 8, { class: "f1" }], ["bob", "q6", 8, { course: "other" }]]) {
    r = await share(who, name, 20, { best, course: "c0ffee", ...more });
    if (r.code !== 200) check("shared to compare", false, r);
  }
  r = await ask("ann", "GET", "/replays?course=c0ffee&class=club");
  check("others' laps to compare with, the quickest first", r.data.replays.map((x) => x.best).join() === "9.1,9.5", r.data);
  check("and for him, hers", (await ask("bob", "GET", "/replays?course=c0ffee&class=club")).data.replays.map((x) => x.owner).join() === "Ann");
  check("a bad layout", (await ask("ann", "POST", "/replays", { body: file(100), d: about("x4", { course: "a b" }) })).code === 400);

  // So many a day.
  for (let i = 0; i < 7; i++) {
    r = await share("cat", `d${i}`, 10);
    if (i < 6) await ask("cat", "DELETE", `/replays/${r.data.id}`);
  }
  check("eight in a day, deleted or not", r.code === 200, r);
  r = await share("cat", "d9", 10);
  check("not nine", r.code === 429, r);

  // One whose file never came goes after an hour; pages of the list.
  const row = (id, uid, at, ready) => `('${id}','${uid}','X','${id}',${at},${ready},1,1,'w','t','adur','club',1,1,NULL,0,0,'1')`;
  const uuid = (n) => `00000000-0000-0000-0000-${String(n).padStart(12, "0")}`;
  s.sql(`INSERT INTO replays (id,uid,owner,replay,created,ready,bytes,driven,what,title,track,class,seconds,cars,best,setup,test,version) VALUES ${
    [row(uuid(999), "zed", Date.now() - 7200_000, 0), ...Array.from({ length: 65 }, (_, i) => row(uuid(i), "zed", 1000 + (i >> 2), 1))].join()}`);
  check("an unfinished one isn't on the list", !(await ask("bob", "GET", "/replays")).data.replays.some((x) => x.id === uuid(999)));
  await share("boss", "b", 10);
  check("and it's cleared", s.sql(`SELECT id FROM replays WHERE id = '${uuid(999)}'`).length === 0);
  const seen = [];
  let after = "", pages = 0;
  do {
    r = await ask("bob", "GET", `/replays?track=adur&after=${after}`);
    seen.push(...r.data.replays.map((x) => x.id));
    after = r.data.next;
  } while (after && ++pages < 9);
  check("65 over three pages, none twice", seen.length === 65 && new Set(seen).size === 65 && pages === 2, [seen.length, pages]);
  const sums = s.sql("SELECT (SELECT sum(bytes) FROM replays) AS a, (SELECT bytes FROM used WHERE who = '*') AS b")[0];
  check("the count matches what's there", sums.a === sums.b, sums);

  // Setup sheets.
  const send = (who, name, more = {}) => ask(who, "POST", "/setups", { body: JSON.stringify({ name, class: "club", track: "cotswold", title: "Cotswold MCC", note: "For a\nhot day", setup: { punch: 7, front: { camber: 1.5 } }, version: "1", ...more }) });
  const sheets = async (who, q = "") => (await ask(who, "GET", `/setups${q}`)).data.setups;
  check("setups: refused without signing in", (await ask("", "GET", "/setups", { auth: "" })).code === 401);
  check("setups: shared", (await send("ann", "Fast \u202eone")).code === 200);
  let got = await sheets("bob");
  check("setups: others see it whole", got.length === 1 && got[0].owner === "Ann" && got[0].name === "Fast one" && got[0].note === "For ahot day" && got[0].setup.front.camber === 1.5 && got[0].mine === 0 && !("uid" in got[0]), got);
  await send("ann", "Fast one", { setup: { punch: 9 } });
  got = await sheets("ann");
  check("setups: the same name again replaces it", got.length === 1 && got[0].setup.punch === 9 && got[0].mine === 1, got);
  await send("ann", "Fast one", { class: "f1", track: "" });
  check("setups: another class's is another", (await sheets("ann")).length === 2 && (await sheets("bob", "?class=f1")).length === 1 && (await sheets("bob", "?track=cotswold")).length === 1 && (await sheets("bob", "?mine=1")).length === 0);
  for (const [what, more] of [["no name", { name: " " }], ["a bad class", { class: "A b" }], ["a bad track", { track: "../x" }], ["no sheet", { setup: [1] }], ["one that's huge", { setup: { a: "x".repeat(9000) } }], ["one that's enormous", { setup: { a: "x".repeat(20000) } }]])
    check(`setups: refused: ${what}`, (await send("bob", "B", more)).code === 400);
  check("setups: refused: rubbish", (await ask("bob", "POST", "/setups", { body: "{" })).code === 400);
  await send("ann", "Three");
  r = await send("ann", "Four");
  check("setups: three each", r.code === 507 && /Delete one/.test(r.data.error), r);
  check("setups: but one of the three can be replaced", (await send("ann", "Three")).code === 200);
  await send("ann", "Three");
  r = await send("ann", "Three");
  check("setups: seven times a day", r.code === 429, r);
  await send("bob", "B1");
  await send("bob", "B2");
  r = await send("cat", "C1");
  check("setups: five in all", r.code === 507 && /full for now/.test(r.data.error), r);
  const hers = (await sheets("ann", "?class=f1"))[0].id;
  check("setups: not somebody else's to delete", (await ask("bob", "DELETE", `/setups/${hers}`)).code === 403);
  check("setups: deleted by her, and by an administrator", (await ask("ann", "DELETE", `/setups/${hers}`)).code === 200 && (await ask("boss", "DELETE", `/setups/${(await sheets("bob", "?mine=1"))[0].id}`)).code === 200 && (await ask("ann", "DELETE", `/setups/${hers}`)).code === 404);
  check("setups: and there's room again", (await send("cat", "C1")).code === 200 && (await sheets("cat")).length === 4);
  s.sql(`INSERT INTO setups VALUES ${Array.from({ length: 65 }, (_, i) => `('${uuid(i)}','zed','Z',${1000 + (i >> 2)},'n${i}','mtc','','','','{}','1')`).join()}`);
  const all = [];
  let from = "";
  do {
    r = await ask("bob", "GET", `/setups?class=mtc&after=${from}`);
    all.push(...r.data.setups.map((x) => x.id));
    from = r.data.next;
  } while (from && all.length < 200);
  check("setups: 65 in pages, none twice", all.length === 65 && new Set(all).size === 65, all.length);

  // Test mode's reports.
  const moved = (key, value, more = {}) => ({ key, label: "Grip", value, standard: 100, span: 120, unit: "%", ...more });
  const tested = (more = {}) => ({ class: "club", car: "tc", label: "Novice", name: "More\u202e bite", notes: "Turns in\nbetter", version: "0.80.0", drives: "6.8", track: "cotswold", title: "Cotswold",
    best: 21.5, laps: 9, base: 3, moved: [moved("grip", 110)], setup: { "front.camber": 1.5, tyre: "soft" }, rubbish: 1, ...more });
  const report = (who, more) => ask(who, "POST", "/reports", { body: JSON.stringify(tested(more)) });
  check("reports: refused without signing in", (await ask("", "POST", "/reports", { auth: "", body: "{}" })).code === 401);
  check("reports: sent", (await report("ann")).code === 200);
  for (const [what, more] of [["a made-up class", { class: "../x" }], ["no sliders", { moved: null }], ["a slider that isn't a number", { moved: [moved("grip", "x")] }],
    ["too many sliders", { moved: Array(101).fill(moved("grip", 1)) }], ["an odd setting", { setup: { "a b": 1 } }], ["a nested setting", { setup: { a: {} } }], ["odd physics", { drives: "x" }]]) {
    check(`reports: refused: ${what}`, (await report("bob", more)).code === 400);
  }
  check("reports: only administrators see them", (await ask("ann", "GET", "/reports")).code === 403 && (await ask("bob", "DELETE", `/reports/${uuid(1)}`)).code === 403);
  const all2 = (await ask("boss", "GET", "/reports")).data.reports;
  const one = all2[0];
  check("reports: they see it whole, tidied", all2.length === 1 && one.owner === "Ann" && one.who === "ann" && one.name === "More bite" && one.notes === "Turns inbetter" && one.moved[0].value === 110 &&
    one.setup["front.camber"] === 1.5 && one.best === 21.5 && !("rubbish" in one), one);
  check("reports: with no lap and nothing moved is fine", (await report("ann", { best: null, laps: 0, track: "", moved: [] })).code === 200);
  await report("ann"); await report("ann");
  r = await report("ann");
  check("reports: four a day", r.code === 429, r);
  check("reports: a browser may ask, and read the answer", await (async () => {
    const before = await fetch(s.url + "/reports", { method: "OPTIONS" });
    const answer = await fetch(s.url + "/reports");
    return before.status === 204 && before.headers.get("Access-Control-Allow-Headers").includes("Authorization") && answer.status === 401 && answer.headers.get("Access-Control-Allow-Origin") === "*" &&
      (await fetch(s.url + "/setups")).headers.get("Access-Control-Allow-Origin") === null;
  })());
  s.sql(`INSERT INTO reports VALUES ${Array.from({ length: 101 }, (_, i) => `('${uuid(i)}','zed','Z',${1000 + (i >> 2)},'mtc','1.1','{}')`).join()}`);
  const two = [(await ask("boss", "GET", "/reports")).data];
  two.push((await ask("boss", "GET", `/reports?after=${two[0].next}`)).data);
  check("reports: 105 in two pages, none twice", new Set(two.flatMap((p) => p.reports.map((x) => x.id))).size === 105 && two[1].next === "", two.map((p) => p.reports.length));
  check("reports: full", (await report("bob")).code === 507);
  check("reports: an administrator can delete one", (await ask("boss", "DELETE", `/reports/${one.id}`)).code === 200 && (await ask("boss", "DELETE", `/reports/${one.id}`)).code === 404 && (await report("bob")).code === 200);
} catch (e) {
  check("no errors", false, e.stack);
  console.log(s.log().slice(-3000));
} finally {
  await s.stop();
}
console.log(`${failures} failures`);
process.exit(failures ? 1 : 0);
