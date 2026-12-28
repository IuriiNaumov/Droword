const BASE = process.env.DROWORD_API ?? "https://droword-api.droword.workers.dev";
const KEY = process.env.APP_KEY ?? Buffer.from(
  [0xc3, 0xd5, 0xd0, 0xf8, 0xcb, 0xce, 0xd1, 0xc2, 0xf8, 0x95, 0x9f, 0xc1, 0x9e, 0xc6, 0x96, 0xc4, 0x90, 0xc2, 0x92, 0xc3, 0x94, 0x93, 0xc5, 0x91].map((b) => b ^ 0xa7),
).toString();

const CLIENT_TIMEOUT = { translate: 15, suggest: 15, story: 45, "level-check": 90 };

const PAIRS = [
  { learningLanguage: "Русский", nativeLanguage: "English", level: "A2", words: ["кошка", "дорога", "читать", "быстро"] },
  { learningLanguage: "Español", nativeLanguage: "Русский", level: "B1", words: ["la orilla", "la suerte", "despertarse", "el camino"] },
  { learningLanguage: "日本語", nativeLanguage: "English", level: "A1", words: ["猫", "水", "食べる", "大きい"] },
  { learningLanguage: "Deutsch", nativeLanguage: "Español", level: "A2", words: ["der Baum", "laufen", "die Stadt", "schnell"] },
  { learningLanguage: "العربية", nativeLanguage: "English", level: "A1", words: ["كتاب", "بيت", "ماء", "كبير"] },
];

const only = process.argv.slice(2);
const LEVEL_CHECK_PAIRS = Number(process.env.LEVEL_CHECKS ?? 2);

async function call(route, body) {
  const started = Date.now();
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 120_000);
  try {
    const response = await fetch(`${BASE}/${route}`, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-App-Key": KEY },
      body: JSON.stringify(body),
      signal: controller.signal,
    });
    const text = await response.text();
    let json = null;
    try { json = JSON.parse(text); } catch {}
    return { status: response.status, json, text, seconds: (Date.now() - started) / 1000 };
  } catch (error) {
    return { status: 0, json: null, text: String(error), seconds: (Date.now() - started) / 1000 };
  } finally {
    clearTimeout(timer);
  }
}

const filled = (v) => typeof v === "string" && v.trim().length > 0;

const checks = {
  translate: (pair) => ({
    body: { word: pair.words[0], learningLanguage: pair.learningLanguage, nativeLanguage: pair.nativeLanguage, level: pair.level },
    verify: (j) => [
      filled(j.translation) || "no translation",
      filled(j.example) || "no example",
      filled(j.type) || "no type",
    ],
  }),
  suggest: (pair) => ({
    body: { words: pair.words, learningLanguage: pair.learningLanguage, nativeLanguage: pair.nativeLanguage, level: pair.level },
    verify: (j) => {
      const list = Array.isArray(j.suggestions) ? j.suggestions : [];
      return [
        list.length > 0 || "no suggestions",
        list.every((s) => filled(s.word) && filled(s.translation)) || "suggestion without word or translation",
      ];
    },
  }),
  story: (pair) => ({
    body: { words: pair.words, learningLanguage: pair.learningLanguage, nativeLanguage: pair.nativeLanguage, level: pair.level },
    verify: (j) => {
      const used = Array.isArray(j.usedWords) ? j.usedWords : [];
      return [
        filled(j.title) || "no title",
        filled(j.story) || "no story",
        filled(j.translation) || "no translation",
        used.length >= 2 || `only ${used.length} seed words used`,
        used.every((w) => pair.words.includes(w)) || "usedWords has words that were not offered",
      ];
    },
  }),
  "level-check": (pair) => ({
    body: { learningLanguage: pair.learningLanguage, nativeLanguage: pair.nativeLanguage, level: pair.level },
    verify: (j) => {
      const qs = Array.isArray(j.questions) ? j.questions : [];
      const perLevel = {};
      for (const q of qs) perLevel[q.level] = (perLevel[q.level] ?? 0) + 1;
      const levels = Object.values(perLevel).filter((n) => n >= 2).length;
      return [
        qs.length >= 12 || `only ${qs.length} questions`,
        levels >= 5 || `only ${levels} levels with 2+ questions`,
        qs.every((q) => Array.isArray(q.options) && q.options.includes(q.answer)) || "answer missing from options",
        qs.every((q) => q.options.length >= 3) || "question with fewer than 3 options",
      ];
    },
  }),
};

const jobs = [];
for (const [route, make] of Object.entries(checks)) {
  if (only.length && !only.includes(route)) continue;
  const pairs = route === "level-check" ? PAIRS.slice(0, LEVEL_CHECK_PAIRS) : PAIRS;
  for (const pair of pairs) jobs.push({ route, pair, ...make(pair) });
}

let failures = 0;
const rows = [];
for (let i = 0; i < jobs.length; i += 3) {
  const batch = jobs.slice(i, i + 3);
  const results = await Promise.all(batch.map((job) => call(job.route, job.body)));
  batch.forEach((job, k) => {
    const r = results[k];
    const limit = CLIENT_TIMEOUT[job.route];
    const problems = [];
    if (r.status !== 200) problems.push(`HTTP ${r.status}: ${r.text.slice(0, 120)}`);
    else if (!r.json) problems.push("not JSON");
    else problems.push(...job.verify(r.json).filter((x) => x !== true));
    if (r.seconds > limit) problems.push(`${r.seconds.toFixed(1)}s is over the app's ${limit}s timeout`);
    if (problems.length) failures += 1;
    rows.push({ route: job.route, pair: `${job.pair.learningLanguage} ← ${job.pair.nativeLanguage}`, seconds: r.seconds.toFixed(1), result: problems.length ? `✖ ${problems.join("; ")}` : "✔" });
  });
}

const width = Math.max(...rows.map((r) => r.route.length));
const pairWidth = Math.max(...rows.map((r) => r.pair.length));
for (const r of rows) {
  console.log(`${r.route.padEnd(width)}  ${r.pair.padEnd(pairWidth)}  ${r.seconds.padStart(5)}s  ${r.result}`);
}
console.log(`\n${rows.length - failures}/${rows.length} passed`);
process.exit(failures ? 1 : 0);
