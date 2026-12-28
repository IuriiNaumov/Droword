import { test } from "node:test";
import assert from "node:assert/strict";
import { handleCheckAnswer, handleLevelCheck, handlePath, handleStep } from "../src/learn";
import { handlePack } from "../src/packs";
import { handleEvents } from "../src/events";
import { allowIP, bodyTooLarge, clipText, keysEqual, rateBucket, takeList } from "../src/guard";
import { calls, env, fakeCache, fakeClaude, post } from "./support";

const french = { learningLanguage: "Français", nativeLanguage: "Русский", level: "A1" };
const japanese = { learningLanguage: "日本語", nativeLanguage: "Русский", level: "A1" };

test("guard helpers clip input and compare keys", () => {
  assert.equal(clipText("  hi  ", 10), "hi");
  assert.equal(clipText("", 10), null);
  assert.equal(clipText("x".repeat(11), 10), null);
  assert.equal(clipText(42, 10), null);
  assert.deepEqual(takeList([" a ", 3, "", "b"], 5), ["a", "b"]);
  assert.equal(takeList([], 5), null);
  assert.ok(keysEqual("abc", "abc"));
  assert.ok(!keysEqual("abc", "abd"));
  assert.ok(!keysEqual("abc", "abcd"));
  const big = new Request("https://x.test", { method: "POST", headers: { "content-length": "9999999" }, body: "{}" });
  assert.ok(bodyTooLarge(big));
});

test("rate limit stops a single IP after the per-minute cap", async () => {
  fakeCache();
  const request = post("/level-check", {});
  const results: boolean[] = [];
  for (let i = 0; i < 5; i++) results.push(await allowIP(request, "/level-check"));
  assert.deepEqual(results, [true, true, true, true, false]);
});

test("tts prefetch has its own bucket, so taps keep working", async () => {
  fakeCache();
  const prefetch = new Request("https://x.test/tts", { method: "POST", headers: { "X-TTS-Prefetch": "1" }, body: "{}" });
  const tap = post("/tts", {});
  assert.equal(rateBucket(prefetch, "/tts"), "/tts-prefetch");
  assert.equal(rateBucket(tap, "/tts"), "/tts");
  assert.equal(rateBucket(prefetch, "/translate"), "/translate");
  for (let i = 0; i < 10; i++) assert.ok(await allowIP(prefetch, rateBucket(prefetch, "/tts")));
  assert.ok(!(await allowIP(prefetch, rateBucket(prefetch, "/tts"))));
  assert.ok(await allowIP(tap, rateBucket(tap, "/tts")));
});

test("path: ids are cleaned, unknown kinds become grammar, no fix- ids", async () => {
  fakeClaude([
    {
      steps: [
        { id: "Greetings Basic", kind: "phrases", title: "Bonjour", goal: "Say hi" },
        { id: "fix-articles", kind: "grammar", title: "Articles", goal: "" },
        { id: "weird", kind: "dance", title: "Danse", goal: "" },
        { id: "", kind: "grammar", title: "No id", goal: "" },
        { id: "cafe", kind: "listening", title: "Au café", goal: "" },
      ],
    },
  ]);
  const response = await handlePath(post("/path", { ...french, knownWords: [], doneTitles: [] }), env);
  const body = await response.json();
  assert.equal(response.status, 200);
  assert.deepEqual(body.steps.map((s: any) => s.id), ["greetings-basic", "step-articles", "weird", "cafe"]);
  assert.equal(body.steps[2].kind, "grammar");
  assert.doesNotMatch(calls[0].prompt, /alphabet, letters or the writing system/);
});

test("path: other scripts never plan alphabet steps", async () => {
  fakeClaude([{ steps: Array.from({ length: 12 }, (_, i) => ({ id: `s${i}`, kind: "grammar", title: `T${i}`, goal: "" })) }]);
  await handlePath(post("/path", { ...japanese, knownWords: [], doneTitles: [] }), env);
  assert.match(calls[0].prompt, /do not plan steps about the alphabet/);
});

test("path: too few steps or a broken reply is an error", async () => {
  fakeClaude([{ steps: [{ id: "a", kind: "grammar", title: "A" }] }]);
  assert.equal((await handlePath(post("/path", french), env)).status, 502);
  fakeClaude(["not json", "still not json", "nope", "nope"]);
  assert.equal((await handlePath(post("/path", french), env)).status, 502);
  assert.deepEqual(calls.map((c) => c.model), ["claude-sonnet-5-5", "claude-sonnet-5-5", "claude-haiku-5-5", "claude-haiku-5-5"]);
});

test("step: broken exercises are dropped or repaired", async () => {
  fakeClaude([
    {
      explanation: "Le, la, les.",
      examples: [{ text: "Le chat dort.", translation: "Кот спит." }],
      dialog: [
        { speaker: "A", text: "Salut", translation: "Привет" },
        { speaker: "A", text: "Ça va ?", translation: "Как дела?" },
      ],
      exercises: [
        { type: "choice", prompt: "___ chat", options: ["la", "les"], answer: "le", why: "" },
        { type: "order", prompt: "Привет", options: [], answer: "Oui", why: "" },
        { type: "order", prompt: "Кот спит", options: [], answer: "Le chat dort", why: "" },
        { type: "type", prompt: "Напиши", options: [], answer: "x".repeat(40), why: "" },
        { type: "type", prompt: "Напиши «кот»", options: [], answer: "chat", why: "" },
        { type: "choice", prompt: "", options: ["a", "b"], answer: "a", why: "" },
      ],
      words: [{ word: "le chat", translation: "кот" }, { word: "", translation: "x" }],
      question: "Tu as un chat ?",
      questionHint: "Ответь одним предложением",
    },
  ]);
  const response = await handleStep(post("/step", { ...french, title: "Articles", kind: "listening" }), env);
  const body = await response.json();
  assert.equal(response.status, 200);
  assert.deepEqual(body.exercises.map((e: any) => e.answer), ["le", "Le chat dort", "chat"]);
  assert.ok(body.exercises[0].options.includes("le"));
  assert.deepEqual(body.dialog.map((l: any) => l.speaker), ["A", "B"]);
  assert.equal(body.words.length, 1);
  assert.equal(body.letters, undefined);
});

test("step: beginners in another script get no typing", async () => {
  fakeClaude([
    {
      explanation: "は",
      examples: [],
      dialog: [],
      exercises: [
        { type: "type", prompt: "Напиши", options: [], answer: "ねこ", why: "" },
        { type: "choice", prompt: "___ です", options: ["ねこ", "いぬ"], answer: "ねこ", why: "" },
        { type: "order", prompt: "Это кот", options: [], answer: "これは ねこ です", why: "" },
      ],
      words: [],
      question: "",
      questionHint: "",
    },
  ]);
  const body = await (await handleStep(post("/step", { ...japanese, title: "は", kind: "grammar" }), env)).json();
  assert.deepEqual(body.exercises.map((e: any) => e.type), ["choice", "order"]);
  assert.match(calls[0].prompt, /reading/);
});

test("step: fewer than two good exercises is an error", async () => {
  fakeClaude([{ explanation: "", exercises: [{ type: "choice", prompt: "a", options: ["x", "y"], answer: "x" }] }]);
  assert.equal((await handleStep(post("/step", { ...french, title: "T" }), env)).status, 502);
  assert.equal((await handleStep(post("/step", { ...french }), env)).status, 400);
});

test("check-answer and level-check keep only usable data", async () => {
  fakeClaude([{ ok: false, corrected: "Je suis content.", note: "Род", mistakes: [{ label: "Согласование", fix: "contente → content" }] }]);
  const check = await (await handleCheckAnswer(post("/check-answer", { ...french, question: "Ça va ?", answer: "Je suis contente." }), env)).json();
  assert.equal(check.ok, false);
  assert.equal(check.mistakes[0].label, "Согласование");
  assert.equal((await handleCheckAnswer(post("/check-answer", { ...french, answer: "" }), env)).status, 400);

  const levels = ["A1", "A2", "B1", "B2", "C1", "C2"];
  const questions = Array.from({ length: 24 }, (_, i) => ({ level: levels[Math.floor(i / 4)], prompt: `Q${i} ___`, options: ["a", "b", "c"], answer: i % 4 === 0 && i < 12 ? "z" : "a" }));
  fakeClaude([{ questions }, { good: questions.map((_, i) => i).filter((i) => i !== 23) }]);
  const level = await (await handleLevelCheck(post("/level-check", french), env)).json();
  assert.equal(level.questions.length, 18);
  assert.equal(level.questions.filter((q: any) => q.level === "C2").length, 3);
  assert.equal(level.questions.some((q: any) => q.prompt.startsWith("Q23 ")), false);

  const repeated = { level: "B1", prompt: "Если бы у меня было время, я ___ тебе помог.", options: ["помог бы", "помогу", "помогаю"], answer: "помог бы" };
  fakeClaude([{ questions: [repeated, ...questions] }, null, null]);
  const kept = await (await handleLevelCheck(post("/level-check", french), env)).json();
  assert.equal(kept.questions.some((q: any) => q.prompt === repeated.prompt), false);

  fakeClaude([{ questions }, { good: [0, 1, 2] }]);
  assert.equal((await handleLevelCheck(post("/level-check", french), env)).status, 502);
  fakeClaude([{ questions: questions.map((q) => ({ ...q, level: "B1" })) }, null, null]);
  assert.equal((await handleLevelCheck(post("/level-check", french), env)).status, 502);
});

test("packs: validated, deduplicated, capitalized and cached", async () => {
  const cache = fakeCache();
  const headwords = Array.from({ length: 20 }, (_, i) => `la chose${i}`);
  const card = (word: string) => ({ word, translation: "вещь", type: "noun", example: "une chose.", collocations: ["a", "b"], forms: [] });
  fakeClaude([
    { words: [...headwords, "la chose0"] },
    (prompt: string) => ({ cards: headwords.filter((w) => prompt.includes(w + ",") || prompt.includes(w + "\n")).map(card) }),
    (prompt: string) => ({ cards: headwords.filter((w) => prompt.includes(w + ",") || prompt.includes(w + "\n")).map(card) }),
  ]);
  const response = await handlePack(post("/pack", { pack: "food", learningLanguage: "Français", nativeLanguage: "Русский" }), env);
  const body = await response.json();
  assert.equal(response.status, 200);
  assert.equal(body.cards.length, 20);
  assert.equal(new Set(body.cards.map((c: any) => c.word)).size, 20);
  assert.equal(body.cards[0].word, "La chose0");
  assert.equal(body.cards[0].example, "Une chose.");
  assert.equal(calls[1].model, "claude-sonnet-5-5");
  assert.equal(cache.size, 1);

  fakeClaude([]);
  const again = await handlePack(post("/pack", { pack: "food", learningLanguage: "Français", nativeLanguage: "Русский" }), env);
  assert.equal((await again.json()).cards.length, 20);
  assert.equal(calls.length, 0);

  assert.equal((await handlePack(post("/pack", { pack: "unknown", learningLanguage: "Français", nativeLanguage: "Русский" }), env)).status, 400);
});

test("packs: thin results are not cached", async () => {
  const cache = fakeCache();
  const headwords = Array.from({ length: 12 }, (_, i) => `mot${i}`);
  fakeClaude([
    { words: headwords },
    { cards: headwords.slice(0, 6).map((w) => ({ word: w, translation: "слово" })) },
    { cards: headwords.slice(6).map((w) => ({ word: w, translation: "слово" })) },
  ]);
  const response = await handlePack(post("/pack", { pack: "basics", learningLanguage: "Français", nativeLanguage: "Русский" }), env);
  assert.equal((await response.json()).cards.length, 12);
  assert.equal(cache.size, 0);
});

test("packs: top verbs is a pack of ten dictionary-form verbs", async () => {
  const cache = fakeCache();
  const verbs = ["être", "avoir", "faire", "aller", "dire", "pouvoir", "vouloir", "savoir", "voir", "venir", "prendre", "devoir"];
  fakeClaude([
    { words: verbs },
    { cards: verbs.slice(0, 5).map((w) => ({ word: w, translation: "глагол", type: "verb" })) },
    { cards: verbs.slice(5, 10).map((w) => ({ word: w, translation: "глагол", type: "verb" })) },
  ]);
  const response = await handlePack(post("/pack", { pack: "verbs", learningLanguage: "Français", nativeLanguage: "Русский" }), env);
  const body = await response.json();
  assert.equal(response.status, 200);
  assert.deepEqual(body.cards.map((c: any) => c.word), ["Être", "Avoir", "Faire", "Aller", "Dire", "Pouvoir", "Vouloir", "Savoir", "Voir", "Venir"]);
  assert.match(calls[0].prompt, /10 most frequent Français verbs/);
  assert.equal(cache.size, 1);
});

test("events: only well-formed names are stored", async () => {
  const points: any[] = [];
  const dataset = { writeDataPoint: (point: any) => points.push(point) };
  const request = post("/events", {
    installID: "abc",
    appVersion: "1.0",
    events: [{ name: "lesson_done", props: { b: 1, a: "x" } }, { name: "Bad Name" }, { name: "x" }, { name: "story_open" }],
  });
  const body = await (await handleEvents(request, dataset)).json();
  assert.equal(body.stored, 2);
  assert.deepEqual(points.map((p) => p.blobs[0]), ["lesson_done", "story_open"]);
  assert.equal(points[0].blobs[6], "a=x");
  assert.equal((await handleEvents(new Request("https://x.test", { method: "POST", body: "{" }), dataset)).status, 400);
});
