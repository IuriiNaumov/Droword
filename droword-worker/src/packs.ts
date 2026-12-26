import { clipText } from "./guard";
import { askClaude, needsReadingFor } from "./learn";

type PackEnv = { ANTHROPIC_API_KEY: string };

const PACKS: Record<string, string> = {
  basics: "the most essential everyday words: greetings, yes/no, polite words, people, time, common verbs and adjectives",
  food: "food and drinks: meals, common dishes, fruit, vegetables, drinks, eating and ordering",
  travel: "travel: transport, tickets, hotel, places in a city, directions, sightseeing",
  shopping: "shopping: shops, money, prices, paying, sizes, clothes, buying things",
  daily_life: "daily life: home, rooms, furniture, routine actions, work and family",
  verbs: "the most frequent verbs",
};

const SIZES: Record<string, number> = { verbs: 10 };

function packSize(pack: string): number {
  return SIZES[pack] ?? PACK_SIZE;
}

const VERSION = "v2";
const PACK_SIZE = 20;
const MODEL = "claude-sonnet-5-5";

async function ask(env: PackEnv, prompt: string, maxTokens: number): Promise<any | null> {
  return (await askClaude(env, prompt, maxTokens, MODEL)) ?? (await askClaude(env, prompt, maxTokens));
}

function standardRule(learning: string): string {
  return `- Use standard, modern, correctly spelled ${learning} as a careful native teacher would write it: no regional slang, no words borrowed from neighbouring languages, no typos.`;
}

function json(data: unknown, status = 200, extra: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json; charset=utf-8", ...extra },
  });
}

function text(value: unknown, max: number): string {
  return typeof value === "string" ? value.trim().slice(0, max) : "";
}

function list(value: unknown, maxItems: number, maxLength: number): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === "string")
    .map((item) => item.trim().slice(0, maxLength))
    .filter(Boolean)
    .slice(0, maxItems);
}

function capitalizeFirst(value: string): string {
  if (!value) return value;
  const first = value[0];
  return first.toLocaleUpperCase() + value.slice(1);
}

function cacheKey(pack: string, learning: string, native: string): Request {
  const id = [VERSION, pack, learning, native].map(encodeURIComponent).join("/");
  return new Request(`https://droword-cache.internal/pack/${id}`);
}

function genderRule(learning: string): string {
  return `- "word": the dictionary form. For nouns in languages with grammatical gender or articles (French, Spanish, Italian, Portuguese, German, Dutch, Swedish, Norwegian, Danish, Greek, Romanian…), put the definite article in front, lowercase ("la plage", "der Bahnhof", "el pan"). Otherwise no article. Write it exactly as a native speaker of ${learning} would.`;
}

async function headwords(env: PackEnv, pack: string, learning: string, native: string): Promise<string[]> {
  const size = packSize(pack);
  const prompt = pack === "verbs"
    ? `List the ${size} most frequent ${learning} verbs in everyday speech, most frequent first, for a beginner.
The learner's native language is ${native}.
- "word": the dictionary form of the verb as a ${learning} dictionary lists it (the infinitive where the language has one), no article, no pronoun, lowercase.
${standardRule(learning)}
- Only verbs, ${size} different ones. Include the core verbs a beginner needs first (for example be, have, do, go, want, can) when ${learning} uses them as separate verbs.

Return JSON: { "words": ["...", "..."] }`
    : `List exactly ${PACK_SIZE} different ${learning} words for a beginner (A1–A2) word pack about ${PACKS[pack]}.
The learner's native language is ${native}.
${genderRule(learning)}
${standardRule(learning)}
- Very common, useful words only. Mix nouns, verbs and a few adjectives or phrases where natural. No duplicates, no proper names.

Return JSON: { "words": ["...", "..."] }`;
  const parsed = await ask(env, prompt, 700);
  return Array.from(new Set(list(parsed?.words, size + 4, 60))).slice(0, size);
}

async function cards(env: PackEnv, batch: string[], pack: string, learning: string, native: string): Promise<any[]> {
  const reading = needsReadingFor(learning, native);
  const prompt = `Write dictionary cards for these ${learning} words from a beginner word pack about ${pack.replace("_", " ")}. The learner's native language is ${native}.

Words: ${batch.join(", ")}

For each word, in the same order:
${genderRule(learning)}
${standardRule(learning)}
- "translation": the most common ${native} meaning, short.
- "type": part of speech in English (noun, verb, adjective, adverb, phrase, …).
- "transcription": ${reading ? "Latin-letter reading (pinyin with tones for Chinese, Hepburn romaji for Japanese, standard romanization otherwise)" : "IPA in slashes"}.
- "example": one short, natural ${learning} sentence at A1–A2 that uses the word the way a native would (start with a capital letter where the script has case; never Title Case; never capitalize the headword mid-sentence). No filler like "I use X every day" or "Today we talk about X".
- "forms": every inflected form of the word that appears in the example or collocations, copied exactly; [] if none.
- "explanation": one short sentence in ${native} about what it means or when to use it.
- "collocations": 2–3 very common short phrases with the word, only in ${learning}, grammatically correct (right gender and agreement).
- "synonyms": 0–2 common synonyms in ${learning}; [] if none.
- "antonyms": 0–1 common antonym in ${learning}; [] if none.

Return JSON: { "cards": [ { "word": "...", "translation": "...", "type": "...", "transcription": "...", "example": "...", "forms": [], "explanation": "...", "collocations": [], "synonyms": [], "antonyms": [] } ] }`;
  const parsed = await ask(env, prompt, 3200);
  if (!Array.isArray(parsed?.cards)) return [];
  return parsed.cards
    .map((card: any) => ({
      word: capitalizeFirst(text(card?.word, 60)),
      translation: capitalizeFirst(text(card?.translation, 120)),
      type: text(card?.type, 30),
      transcription: text(card?.transcription, 80),
      example: capitalizeFirst(text(card?.example, 220)),
      forms: list(card?.forms, 6, 60),
      explanation: text(card?.explanation, 240),
      collocations: list(card?.collocations, 3, 60),
      synonyms: list(card?.synonyms, 2, 60),
      antonyms: list(card?.antonyms, 1, 60),
    }))
    .filter((card: { word: string; translation: string }) => card.word && card.translation);
}

export async function handlePack(request: Request, env: PackEnv): Promise<Response> {
  const raw = await request.json<any>();
  const pack = text(raw?.pack, 20);
  const learning = clipText(raw?.learningLanguage, 48);
  const native = clipText(raw?.nativeLanguage, 48);
  if (!PACKS[pack] || !learning || !native) {
    return json({ error: "Missing or unknown fields: pack, learningLanguage, nativeLanguage" }, 400);
  }

  const cache = caches.default;
  const key = cacheKey(pack, learning, native);
  const hit = await cache.match(key);
  if (hit) return hit;

  const size = packSize(pack);
  const minimum = Math.ceil(size / 2);
  const words = await headwords(env, pack, learning, native);
  if (words.length < minimum) return json({ error: "Upstream error" }, 502);

  const half = Math.ceil(words.length / 2);
  const [first, second] = await Promise.all([
    cards(env, words.slice(0, half), pack, learning, native),
    cards(env, words.slice(half), pack, learning, native),
  ]);
  const seen = new Set<string>();
  const all = [...first, ...second].filter((card) => {
    const id = card.word.toLowerCase();
    if (seen.has(id)) return false;
    seen.add(id);
    return true;
  });
  if (all.length < minimum) return json({ error: "Upstream error" }, 502);

  const response = json({ pack, cards: all }, 200, { "Cache-Control": "max-age=2592000" });
  if (all.length >= Math.ceil(size * 0.75)) {
    await cache.put(key, response.clone());
  }
  return response;
}
