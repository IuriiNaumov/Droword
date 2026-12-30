import { test } from "node:test";
import assert from "node:assert/strict";
import worker from "../src/index";
import { calls, fakeCache, fakeClaude } from "./support";

const env = { ANTHROPIC_API_KEY: "test", OPENAI_API_KEY: "openai", APP_KEY: "app-key" } as any;
const pair = { learningLanguage: "Français", nativeLanguage: "Русский", level: "A1" };

function call(path: string, body: unknown, extra: Record<string, unknown> = {}, key = "app-key") {
  fakeCache();
  const request = new Request(`https://example.test${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "CF-Connecting-IP": "198.51.100.9", "X-App-Key": key },
    body: JSON.stringify(body),
  });
  return worker.fetch(request, { ...env, ...extra });
}

function get(path: string, language = "en") {
  return worker.fetch(new Request(`https://example.test${path}`, { headers: { "Accept-Language": language } }), env);
}

function token(value: unknown): string {
  return Buffer.from(JSON.stringify(value)).toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

type Sent = { url: string; body: string; headers: Record<string, string> };

function fakeFetch(handler: (sent: Sent) => Response): Sent[] {
  const sent: Sent[] = [];
  (globalThis as any).fetch = async (url: string, init: { body?: string; headers?: Record<string, string> } = {}) => {
    const entry = { url: String(url), body: init.body ?? "", headers: init.headers ?? {} };
    sent.push(entry);
    return handler(entry);
  };
  return sent;
}

test("requests without the app key or with the wrong method are refused", async () => {
  fakeClaude([]);
  assert.equal((await call("/translate", { word: "chat", ...pair }, {}, "wrong")).status, 401);
  assert.equal((await call("/nowhere", {})).status, 404);
  const put = await worker.fetch(new Request("https://example.test/translate", { method: "PUT", body: "{}" }), env);
  assert.equal(put.status, 405);
  assert.equal(calls.length, 0);
});

test("translate: required fields, capitalised translation, upstream errors", async () => {
  fakeClaude([]);
  assert.equal((await call("/translate", { word: "", ...pair })).status, 400);

  fakeClaude([`Here you go: {"translation":"кошка","example":"Le chat dort.","type":"сущ.","forms":[]}`]);
  const ok = await call("/translate", { word: "chat", ...pair });
  assert.equal(ok.status, 200);
  const body: any = await ok.json();
  assert.equal(body.translation, "Кошка");
  assert.match(calls[0].prompt, /Source language: Français/);
  assert.match(calls[0].prompt, /Target language: Русский/);

  fakeClaude([null]);
  assert.equal((await call("/translate", { word: "chat", ...pair })).status, 502);
  fakeClaude(["no json here"]);
  assert.equal((await call("/translate", { word: "chat", ...pair })).status, 502);
});

test("translate: Japanese A1 asks for kana only", async () => {
  fakeClaude([{ translation: "есть" }]);
  await call("/translate", { word: "たべる", learningLanguage: "日本語", nativeLanguage: "Русский", level: "A1" });
  assert.match(calls[0].prompt, /ONLY in hiragana and katakana/);
});

test("suggest: words and translations start with a capital, topics reach the prompt", async () => {
  fakeClaude([{ topic: "food", suggestions: [{ word: "pain", translation: "хлеб" }, { word: "日本", translation: "япония" }] }]);
  const response = await call("/suggest", { words: ["fromage"], ...pair, preferredTopics: ["food"] });
  const body: any = await response.json();
  assert.deepEqual(body.suggestions.map((s: any) => [s.word, s.translation]), [["Pain", "Хлеб"], ["日本", "Япония"]]);
  assert.match(calls[0].prompt, /preferred topics: food/);

  fakeClaude([]);
  assert.equal((await call("/suggest", { words: [], ...pair })).status, 400);
});

test("extract-words: needs text or an image, sends pasted text to the model", async () => {
  fakeClaude([]);
  assert.equal((await call("/extract-words", { ...pair })).status, 400);

  fakeClaude([{ words: [{ word: "Le marché", translation: "Рынок" }] }]);
  const response = await call("/extract-words", { ...pair, text: "Je vais au marché." });
  const body: any = await response.json();
  assert.equal(body.words[0].word, "Le marché");
  const content = calls[0].prompt as unknown as { type: string; text: string }[];
  assert.equal(content.length, 1);
  assert.match(content[0].text, /TEXT:\nJe vais au marché\./);
  assert.equal(calls[0].model, "claude-sonnet-5-5");
});

test("extract-words: an image goes first, a huge image is refused", async () => {
  fakeClaude([{ words: [] }]);
  await call("/extract-words", { ...pair, image: "aGVsbG8=" });
  const content = calls[0].prompt as unknown as { type: string }[];
  assert.deepEqual(content.map((part) => part.type), ["image", "text"]);

  fakeClaude([]);
  assert.equal((await call("/extract-words", { ...pair, image: "a".repeat(9_000_000) })).status, 400);
});

test("story: two candidate words are enough, no retry", async () => {
  fakeClaude([{ title: "Au marché", story: "…", translation: "…", usedWords: ["pain", "Fromage"] }]);
  const response = await call("/story", { words: ["pain", "fromage", "lait"], ...pair });
  const body: any = await response.json();
  assert.deepEqual(body.usedWords, ["pain", "fromage"]);
  assert.equal(calls.length, 1);
});

test("story: retries once when fewer than two words land, ignores invented words", async () => {
  fakeClaude([
    { title: "A", story: "one", usedWords: ["pain", "baguette"] },
    { title: "B", story: "two", usedWords: ["pain", "lait"] },
  ]);
  const response = await call("/story", { words: ["pain", "fromage", "lait"], ...pair });
  const body: any = await response.json();
  assert.equal(calls.length, 2);
  assert.match(calls[1].prompt, /exactly 2 candidate words/);
  assert.equal(body.title, "B");
  assert.deepEqual(body.usedWords, ["pain", "lait"]);
});

test("story: a failed retry keeps the first story", async () => {
  fakeClaude([{ title: "A", story: "one", usedWords: ["pain"] }, null]);
  const body: any = await (await call("/story", { words: ["pain", "fromage", "lait"], ...pair })).json();
  assert.equal(body.title, "A");
  assert.deepEqual(body.usedWords, ["pain"]);
});

test("forms: only real forms from the sentences, never the headword", async () => {
  fakeClaude([{ forms: ["suis", "Suis", "es", "être", "fut", " ", 3] }]);
  const response = await call("/forms", { word: "être", sentences: ["Je suis là.", "Tu es ici."], learningLanguage: "Français" });
  const body: any = await response.json();
  assert.deepEqual(body.forms, ["suis", "es"]);

  fakeClaude([]);
  assert.equal((await call("/forms", { word: "être", sentences: [], learningLanguage: "Français" })).status, 400);
});

test("conjugate: drops empty rows and empty tenses, not a verb means no tables", async () => {
  fakeClaude([
    {
      isVerb: true,
      tenses: [
        { name: "Настоящее", original: "Présent", rows: [{ person: "je", form: "suis" }, { person: "tu", form: "" }] },
        { name: "", original: "Passé", rows: [{ person: "je", form: "fus" }] },
        { name: "Будущее", original: "Futur", rows: [] },
      ],
    },
  ]);
  const body: any = await (await call("/conjugate", { word: "être", ...pair })).json();
  assert.equal(body.isVerb, true);
  assert.deepEqual(body.tenses, [{ name: "Настоящее", original: "Présent", rows: [{ person: "je", form: "suis" }] }]);

  fakeClaude([{ isVerb: false, tenses: [] }]);
  const noun: any = await (await call("/conjugate", { word: "table", ...pair })).json();
  assert.deepEqual(noun, { isVerb: false, tenses: [] });
});

test("check-sentence: normalises the reply and falls back to the learner's sentence", async () => {
  fakeClaude([{ ok: "yes", note: "  Отлично!  " }]);
  const body: any = await (await call("/check-sentence", { word: "chat", sentence: "Le chat dort", ...pair })).json();
  assert.deepEqual(body, { usesWord: true, ok: false, corrected: "Le chat dort", note: "Отлично!" });

  fakeClaude([{ usesWord: false, ok: true, corrected: "Le chien dort.", note: "" }]);
  const other: any = await (await call("/check-sentence", { word: "chat", sentence: "Le chien dort", ...pair })).json();
  assert.equal(other.usesWord, false);

  fakeClaude([]);
  assert.equal((await call("/check-sentence", { word: "chat", sentence: "", ...pair })).status, 400);
});

test("tts: Azure speaks with the native voice of the card's language", async () => {
  const sent = fakeFetch(() => new Response("mp3", { status: 200 }));
  const response = await call("/tts", { text: "<chat> & co", voice: "verse", language: "Français" }, { AZURE_SPEECH_KEY: "k", AZURE_SPEECH_REGION: "westeurope" });
  assert.equal(response.status, 200);
  assert.equal(response.headers.get("Content-Type"), "audio/mpeg");
  assert.equal(sent.length, 1);
  assert.match(sent[0].url, /westeurope\.tts\.speech\.microsoft\.com/);
  assert.match(sent[0].body, /fr-FR-HenriNeural/);
  assert.match(sent[0].body, /&lt;chat&gt; &amp; co/);
});

test("tts: a picked Azure voice is used only for its own locale", async () => {
  const sent = fakeFetch(() => new Response("mp3", { status: 200 }));
  const azure = { AZURE_SPEECH_KEY: "k", AZURE_SPEECH_REGION: "westeurope" };
  await call("/tts", { text: "bonjour", voice: "fr-FR-VivienneNeural", language: "Français" }, azure);
  assert.match(sent[0].body, /fr-FR-VivienneNeural/);
  await call("/tts", { text: "hola", voice: "fr-FR-VivienneNeural", language: "Español" }, azure);
  assert.match(sent[1].body, /es-ES-ElviraNeural/);
});

test("tts: falls back to OpenAI with a native accent when Azure fails", async () => {
  const sent = fakeFetch((request) =>
    request.url.includes("microsoft") ? new Response("down", { status: 503 }) : new Response("mp3", { status: 200 })
  );
  const response = await call("/tts", { text: "Guten Tag", language: "Deutsch" }, { AZURE_SPEECH_KEY: "k", AZURE_SPEECH_REGION: "westeurope" });
  assert.equal(response.status, 200);
  assert.equal(sent.length, 2);
  const openai = JSON.parse(sent[1].body);
  assert.equal(openai.voice, "coral");
  assert.match(openai.instructions, /native German speaker/);

  fakeFetch(() => new Response("nope", { status: 500 }));
  assert.equal((await call("/tts", { text: "Guten Tag", language: "Deutsch" })).status, 502);
  assert.equal((await call("/tts", { text: "" })).status, 400);
});

test("voices: native neural voices for the language, defaults first, cached", async () => {
  const list = [
    { ShortName: "fr-FR-VivienneNeural", DisplayName: "Vivienne", Gender: "Female", Locale: "fr-FR" },
    { ShortName: "fr-FR-HenriNeural", DisplayName: "Henri", Gender: "Male", Locale: "fr-FR", VoiceTag: { VoicePersonalities: ["Warm", "Confident", "Clear", "Calm"] } },
    { ShortName: "fr-FR-DeniseNeural", DisplayName: "Denise", Gender: "Female", Locale: "fr-FR" },
    { ShortName: "fr-FR-RemyMultilingualNeural", DisplayName: "Remy", Gender: "Male", Locale: "fr-FR" },
    { ShortName: "fr-CA-SylvieNeural", DisplayName: "Sylvie", Gender: "Female", Locale: "fr-CA" },
    { ShortName: "fr-FR-OldVoice", DisplayName: "Old", Gender: "Female", Locale: "fr-FR", VoiceType: "Standard" },
  ];
  const sent = fakeFetch(() => new Response(JSON.stringify(list), { status: 200 }));
  const azure = { AZURE_SPEECH_KEY: "k", AZURE_SPEECH_REGION: "westeurope" };
  const body: any = await (await call("/voices", { language: "Français" }, azure)).json();
  assert.deepEqual(body.voices.map((v: any) => v.id), ["fr-FR-DeniseNeural", "fr-FR-HenriNeural", "fr-FR-VivienneNeural"]);
  assert.equal(body.voices[1].gender, "male");
  assert.deepEqual(body.voices[1].traits, ["warm", "confident", "clear"]);
  assert.deepEqual(body.voices[0].traits, []);
  assert.equal(sent.length, 1);

  const unknown: any = await (await call("/voices", { language: "Klingon" }, azure)).json();
  assert.deepEqual(unknown, { voices: [], female: null, male: null });
});

test("web card: shows the word, highlights it as a whole word, escapes HTML", async () => {
  const card = token({ w: "chat", t: "кот", e: "Un achat pour le chat.", f: "Français", n: "Русский", x: "<b>hi</b>" });
  const response = await get(`/w/${card}`);
  assert.equal(response.status, 200);
  assert.match(response.headers.get("Content-Type") ?? "", /text\/html/);
  const html = await response.text();
  assert.match(html, /Un achat pour le <b>chat<\/b>\./);
  assert.match(html, /&lt;b&gt;hi&lt;\/b&gt;/);
  assert.match(html, new RegExp(`href="droword://word/${card}"`));
  assert.match(html, /A word for you/);

  const russian = await (await get(`/w/${card}`, "ru-RU")).text();
  assert.match(russian, /Слово для тебя/);
});

test("web card and list: broken tokens get the friendly page", async () => {
  assert.match(await (await get("/w/%%%")).text(), /looks broken/);
  assert.match(await (await get(`/w/${token({ w: "", f: "x", n: "y" })}`)).text(), /looks broken/);
  assert.match(await (await get("/l/abc")).text(), /looks broken/);
});

test("web list: plural title in Russian, caps at 20 words, opens the app", async () => {
  const ws = Array.from({ length: 25 }, (_, i) => ({ w: `mot${i}`, t: `слово${i}` }));
  const list = token({ f: "Français", n: "Русский", ws });
  const html = await (await get(`/l/${list}`, "ru")).text();
  assert.match(html, /20 слов для тебя/);
  assert.equal((html.match(/class="row"/g) ?? []).length, 20);
  assert.match(html, new RegExp(`href="droword://list/${list}"`));
  const two = await (await get(`/l/${token({ f: "Français", n: "Русский", ws: ws.slice(0, 2) })}`, "ru")).text();
  assert.match(two, /2 слова для тебя/);
});

test("universal links: the association file lists the word and list paths", async () => {
  for (const path of ["/.well-known/apple-app-site-association", "/apple-app-site-association"]) {
    const response = await get(path);
    assert.equal(response.headers.get("Content-Type"), "application/json");
    const body: any = await response.json();
    assert.deepEqual(body.applinks.details[0].appIDs, ["587TJ8A7UX.com.droword"]);
    assert.deepEqual(body.applinks.details[0].components, [{ "/": "/w/*" }, { "/": "/l/*" }]);
  }
  assert.equal((await get("/something")).status, 405);
});
