import { clipText } from "./guard";

type LearnEnv = { ANTHROPIC_API_KEY: string };

const LEVELS = ["A1", "A2", "B1", "B2", "C1", "C2"];

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

function fail(message: string, status = 502): Response {
  return json({ error: message }, status);
}

function str(value: unknown, max: number): string {
  if (typeof value !== "string") return "";
  const trimmed = value.trim();
  return trimmed.length > max ? trimmed.slice(0, max).trim() : trimmed;
}

function words(value: unknown, maxItems: number): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === "string")
    .map((item) => item.trim())
    .filter((item) => item.length > 0 && item.length <= 60)
    .slice(0, maxItems);
}

function lines(value: unknown, maxItems: number, maxLength: number): string[] {
  if (!Array.isArray(value)) return [];
  return value
    .filter((item): item is string => typeof item === "string")
    .map((item) => str(item, maxLength))
    .filter((item) => item.length > 0)
    .slice(0, maxItems);
}

function unique(values: string[]): string[] {
  const seen = new Set<string>();
  return values.filter((value) => {
    const key = value.toLowerCase();
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
}

function level(value: unknown): string {
  const code = typeof value === "string" ? value.trim().toUpperCase() : "";
  return LEVELS.includes(code) ? code : "A1";
}

const PLAN_MODEL = "claude-sonnet-5-5";

export async function askClaude(env: LearnEnv, prompt: string, maxTokens: number, model = "claude-haiku-5-5"): Promise<any | null> {
  return (await askOnce(env, prompt, maxTokens, model)) ?? (await askOnce(env, prompt, maxTokens, model));
}

async function askOnce(env: LearnEnv, prompt: string, maxTokens: number, model: string): Promise<any | null> {
  const response = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "x-api-key": env.ANTHROPIC_API_KEY,
      "anthropic-version": "2023-06-01",
    },
    body: JSON.stringify({
      model,
      max_tokens: Math.ceil(maxTokens * 1.3),
      ...(model.startsWith("claude-haiku") ? { thinking: { type: "disabled" }, output_config: { effort: "low" } } : { output_config: { effort: "medium" } }),
      system: "You are a warm, precise language tutor. You always return strictly valid JSON without explanations.",
      messages: [{ role: "user", content: prompt }],
    }),
  });
  if (!response.ok) {
    await response.text();
    return null;
  }
  const body = await response.json<{ content?: { type: string; text?: string }[]; error?: unknown }>();
  if (body.error) return null;
  const text = body.content?.find((c) => c.type === "text")?.text;
  const match = text?.match(/\{[\s\S]*\}/);
  if (!match) return null;
  try {
    return JSON.parse(match[0]);
  } catch {
    return null;
  }
}

type Base = { learningLanguage: string; nativeLanguage: string; level: string };

async function readBase(request: Request): Promise<{ base: Base; raw: any } | Response> {
  const raw = await request.json<any>();
  const learningLanguage = clipText(raw?.learningLanguage, 48);
  const nativeLanguage = clipText(raw?.nativeLanguage, 48);
  if (!learningLanguage || !nativeLanguage) {
    return fail("Missing required fields: learningLanguage, nativeLanguage", 400);
  }
  return { base: { learningLanguage, nativeLanguage, level: level(raw?.level) }, raw };
}

const KINDS = ["grammar", "phrases", "listening", "speaking"];

function script(name: string): string {
  const char = name.trim().codePointAt(0) ?? 0;
  if (char < 0x0250) return "latin";
  if (char >= 0x0370 && char < 0x0400) return "greek";
  if (char >= 0x0400 && char < 0x0530) return "cyrillic";
  if (char >= 0x0590 && char < 0x0600) return "hebrew";
  if (char >= 0x0600 && char < 0x0700) return "arabic";
  if (char >= 0x0900 && char < 0x0980) return "devanagari";
  if (char >= 0x0e00 && char < 0x0e80) return "thai";
  if (char >= 0xac00 && char < 0xd7b0) return "hangul";
  return "cjk";
}

function needsReading(base: Base): boolean {
  const learning = script(base.learningLanguage);
  if (learning === "latin") return false;
  return learning !== script(base.nativeLanguage) || learning === "cjk";
}

export function needsReadingFor(learningLanguage: string, nativeLanguage: string): boolean {
  return needsReading({ learningLanguage, nativeLanguage, level: "A1" });
}

function readingRule(base: Base): string {
  return `a "reading" in Latin letters for every ${base.learningLanguage} text (${
    base.learningLanguage === "中文" ? "pinyin with tone marks" : base.learningLanguage === "日本語" ? "Hepburn romaji" : "standard romanization"
  })`;
}

function isBeginner(base: Base): boolean {
  return base.level === "A1" || base.level === "A2";
}

export async function handlePath(request: Request, env: LearnEnv): Promise<Response> {
  const read = await readBase(request);
  if (read instanceof Response) return read;
  const { base, raw } = read;
  const known = words(raw?.knownWords, 40);
  const done = words(raw?.doneTitles, 30);
  const prompt = `Plan the next small steps for a learner of ${base.learningLanguage} at CEFR ${base.level}. Their native language is ${base.nativeLanguage}.${needsReading(base) ? `\nEvery text they see comes with a Latin-letter reading, so do not plan steps about the alphabet, letters or the writing system.` : ""}
${known.length ? `Words they already saved: ${known.join(", ")}.` : "They are just starting."}
${done.length ? `Steps they already finished (do not repeat them): ${done.join("; ")}.` : ""}

Make exactly 12 steps in the order a good ${base.level} course teaches them for ${base.learningLanguage}. Each step takes 2 minutes and teaches ONE thing.
- Mix kinds: about 6 "grammar" (one rule or form), 3 "phrases" (useful chunks for a real situation), 2 "listening" (a short everyday dialog), 1 "speaking" (say something about yourself).
- Start from what a ${base.level} learner needs first. A1 starts with greetings, saying who you are, the most basic verbs and articles of ${base.learningLanguage}.
- Respect ${base.learningLanguage} specifics (for example articles and gender for French, particles for Japanese, cases for Russian or German, tones for Chinese).
- Every step teaches something different. Use the standard language, not regional dialect forms. Never repeat the same form twice in a title.
- "title": short, in ${base.nativeLanguage}, max 5 words, may include a ${base.learningLanguage} example in it (e.g. "Артикли le, la, les"). Any example in a title is a correct, natural ${base.learningLanguage} phrase, never a word-by-word gloss.
- "goal": one line in ${base.nativeLanguage}, max 12 words: what the learner can do after the step.
- "id": short lowercase slug in English, unique.

Return ONLY valid JSON:
{ "steps": [ { "id": "...", "kind": "grammar", "title": "...", "goal": "..." } ] }`;

  const parsed = (await askClaude(env, prompt, 1400, PLAN_MODEL)) ?? (await askClaude(env, prompt, 1400));
  if (!parsed) return fail("Upstream error");
  const steps = Array.isArray(parsed.steps)
    ? parsed.steps
        .map((step: any) => ({
          id: str(step?.id, 40).toLowerCase().replace(/[^a-z0-9-]+/g, "-").replace(/^fix-+/, "step-"),
          kind: KINDS.includes(step?.kind) ? step.kind : "grammar",
          title: str(step?.title, 60),
          goal: str(step?.goal, 120),
        }))
        .filter((step: { id: string; title: string }) => step.id && step.title)
        .slice(0, 14)
    : [];
  if (steps.length < 4) return fail("Upstream error");
  return json({ level: base.level, steps });
}

export async function handleStep(request: Request, env: LearnEnv): Promise<Response> {
  const read = await readBase(request);
  if (read instanceof Response) return read;
  const { base, raw } = read;
  const title = str(raw?.title, 80);
  const goal = str(raw?.goal, 160);
  const kind = KINDS.includes(raw?.kind) ? raw.kind : "grammar";
  const known = words(raw?.knownWords, 30);
  const mistakes = lines(raw?.mistakes, 6, 180);
  if (!title) return fail("Missing required field: title", 400);

  const listening = kind === "listening";
  const reading = needsReading(base);
  const noTyping = reading && isBeginner(base);
  const prompt = `Write one 2-minute micro lesson for a learner of ${base.learningLanguage} (CEFR ${base.level}, native ${base.nativeLanguage}).
Topic: "${title}"${goal ? ` — goal: ${goal}` : ""}.
${known.length ? `Use these words they know wherever natural: ${known.join(", ")}.` : ""}
${mistakes.length ? `They recently made these mistakes, so aim the lesson at them:\n- ${mistakes.join("\n- ")}` : ""}

Rules:
- "explanation": 2 to 4 short sentences in ${base.nativeLanguage}. Plain words, one idea, like a friendly tutor. No long grammar terms.
- "examples": 3 short sentences in ${base.learningLanguage} at ${base.level} with a ${base.nativeLanguage} "translation".${reading ? `\n- Give ${readingRule(base)}: in examples, dialog lines and words. The learner cannot read the script yet.` : ""}
- "exercises": exactly 4, each about something taught in this lesson. Types:
  - "choice": "prompt" is a ${base.learningLanguage} sentence with "___" for the gap (or a question in ${base.nativeLanguage}), 3 "options", "answer" is one of them.
  - "order": "prompt" is the ${base.nativeLanguage} meaning, "answer" is the ${base.learningLanguage} sentence (3 to 7 words), "options" is [].
  - "type": "prompt" asks to write one word or short form, in ${base.nativeLanguage}, may quote a ${base.learningLanguage} sentence with "___"; "answer" is the exact form; "options" is [].
  ${noTyping ? `Use only "choice" and "order" (the learner has no ${base.learningLanguage} keyboard yet). Choice options are ${base.learningLanguage} text, never only romanization.` : `Use at least one of each type.`} "why": one short line in ${base.nativeLanguage} shown after answering. The answer must follow from the prompt alone.
- ${listening ? `"dialog": a natural everyday dialog of 4 to 6 lines between A and B in ${base.learningLanguage} at ${base.level}, each with a ${base.nativeLanguage} "translation". The exercises must be about what was said in the dialog.` : `"dialog": [].`}
- "words": up to 4 new useful ${base.learningLanguage} words or chunks from this lesson that a ${base.level} learner should save, with a ${base.nativeLanguage} "translation". Skip words from the known list.
- "question": one open question in ${base.learningLanguage} the learner can answer in one sentence using the topic, plus "questionHint" in ${base.nativeLanguage}.${noTyping ? ` Say in the hint that answering in Latin letters is fine.${reading ? ` Add "questionReading" in Latin letters.` : ""}` : reading ? ` Add "questionReading" in Latin letters.` : ""}
- Correct spelling, accents and script for ${base.learningLanguage}.

Return ONLY valid JSON:
{ "explanation": "...", "examples": [ { "text": "...",${reading ? ' "reading": "...",' : ""} "translation": "..." } ], "dialog": [ { "speaker": "A", "text": "...",${reading ? ' "reading": "...",' : ""} "translation": "..." } ], "exercises": [ { "type": "choice", "prompt": "...", "options": ["..."], "answer": "...", "why": "..." } ], "words": [ { "word": "...",${reading ? ' "reading": "...",' : ""} "translation": "..." } ], "question": "...",${reading ? ' "questionReading": "...",' : ""} "questionHint": "..." }`;

  const parsed = await askClaude(env, prompt, reading ? 2800 : 2200);
  if (!parsed) return fail("Upstream error");

  const pairs = (value: unknown, max: number) =>
    Array.isArray(value)
      ? value
          .map((item: any) => ({ text: str(item?.text, 200), reading: str(item?.reading, 240), translation: str(item?.translation, 200) }))
          .filter((item) => item.text)
          .slice(0, max)
      : [];

  const exercises = Array.isArray(parsed.exercises)
    ? parsed.exercises
        .map((item: any) => {
          const type = ["choice", "order", "type"].includes(item?.type) ? item.type : "choice";
          const answer = str(item?.answer, 160);
          let options = Array.isArray(item?.options)
            ? unique(item.options.map((o: unknown) => str(o, 80)).filter((o: string) => o)).slice(0, 4)
            : [];
          if (type === "choice" && answer && !options.includes(answer)) options = [...options.slice(0, 2), answer];
          return { type, prompt: str(item?.prompt, 220), options: type === "choice" ? options : [], answer, why: str(item?.why, 200) };
        })
        .filter((item: any) => item.prompt && item.answer && (item.type !== "choice" || item.options.length >= 2))
        .filter((item: any) => item.type !== "order" || orderable(item.answer))
        .filter((item: any) => item.type !== "type" || (!noTyping && item.answer.length <= 30))
        .slice(0, 6)
    : [];
  if (exercises.length < 2) return fail("Upstream error");

  return json({
    explanation: str(parsed.explanation, 700),
    examples: pairs(parsed.examples, 4),
    dialog: alternate(
      Array.isArray(parsed.dialog)
        ? parsed.dialog
            .map((line: any) => ({
              speaker: str(line?.speaker, 2) === "B" ? "B" : "A",
              text: str(line?.text, 200),
              reading: str(line?.reading, 240),
              translation: str(line?.translation, 200),
            }))
            .filter((line: { text: string }) => line.text)
            .slice(0, 8)
        : []
    ),
    exercises,
    words: Array.isArray(parsed.words)
      ? parsed.words
          .map((item: any) => ({ word: str(item?.word, 60), reading: str(item?.reading, 80), translation: str(item?.translation, 120) }))
          .filter((item: { word: string; translation: string }) => item.word && item.translation)
          .slice(0, 4)
      : [],
    question: str(parsed.question, 200),
    questionReading: str(parsed.questionReading, 240),
    questionHint: str(parsed.questionHint, 200),
  });
}

function orderable(answer: string): boolean {
  const parts = answer.split(/\s+/).filter(Boolean);
  if (parts.length >= 2) return true;
  return [...answer.replace(/[\p{P}\s]/gu, "")].length >= 4;
}

function alternate<T extends { speaker: string }>(lines: T[]): T[] {
  if (lines.length < 2 || lines.some((line) => line.speaker !== lines[0].speaker)) return lines;
  return lines.map((line, index) => ({ ...line, speaker: index % 2 === 0 ? "A" : "B" }));
}

export async function handleCheckAnswer(request: Request, env: LearnEnv): Promise<Response> {
  const read = await readBase(request);
  if (read instanceof Response) return read;
  const { base, raw } = read;
  const question = str(raw?.question, 200);
  const answer = str(raw?.answer, 400);
  const topics = lines(raw?.topics, 24, 60);
  if (!answer) return fail("Missing required field: answer", 400);

  const prompt = `A learner of ${base.learningLanguage} (CEFR ${base.level}, native ${base.nativeLanguage}) answered${question ? ` the question "${question}"` : " freely"}.

Answer: "${answer}"

Check it like a friendly tutor:
- "ok": true if it is understandable, natural and grammatically correct ${base.learningLanguage}. Ignore final punctuation and capitalization.${needsReading(base) && isBeginner(base) ? ` The learner may write in Latin letters (romanization) instead of the ${base.learningLanguage} script; judge it the same way and put the answer in the real script in "corrected".` : ""}
- "corrected": the answer with the smallest fixes. If fine, copy it unchanged.
- "note": one short warm sentence in ${base.nativeLanguage} (max 20 words): praise what works, name the main fix in plain words.
- "mistakes": up to 3 items, one per real mistake. "label": the kind of mistake in ${base.nativeLanguage}, 1 to 3 words, stable and general (for example "Артикли", "Род существительных", "Прошедшее время", "Порядок слов", "Предлоги", "Согласование", "Орфография"). ${topics.length ? `If one of these course topics fits, reuse its wording exactly: ${topics.join("; ")}.` : ""} "fix": "wrong → right" fragment in ${base.learningLanguage}, max 8 words. Empty list when ok.

Return ONLY valid JSON:
{ "ok": true, "corrected": "...", "note": "...", "mistakes": [ { "label": "...", "fix": "..." } ] }`;

  const parsed = await askClaude(env, prompt, 500);
  if (!parsed) return fail("Upstream error");
  const mistakes = Array.isArray(parsed.mistakes)
    ? parsed.mistakes
        .map((item: any) => ({ label: str(item?.label, 40), fix: str(item?.fix, 120) }))
        .filter((item: { label: string }) => item.label)
        .slice(0, 3)
    : [];
  return json({
    ok: parsed.ok === true,
    corrected: str(parsed.corrected, 400) || answer,
    note: str(parsed.note, 240),
    mistakes: parsed.ok === true ? [] : mistakes,
  });
}

type LevelQuestion = { level: string; prompt: string; options: string[]; answer: string };

function gapRepeatsSentence(item: LevelQuestion): boolean {
  if (!/\s/.test(item.prompt)) return false;
  const tokens = (text: string) => text.toLowerCase().split(/[^\p{L}\p{M}\p{N}]+/u).filter((t) => t.length >= 3);
  const rest = new Set(tokens(item.prompt.replace(/_{2,}|…+/g, " ")));
  return tokens(item.answer).some((t) => rest.has(t));
}

function cleanQuestions(raw: unknown): LevelQuestion[] {
  if (!Array.isArray(raw)) return [];
  return raw
    .map((item: any) => {
      const answer = str(item?.answer, 120);
      const options = Array.isArray(item?.options)
        ? unique(item.options.map((o: unknown) => str(o, 120)).filter((o: string) => o)).slice(0, 4)
        : [];
      return { level: level(item?.level), prompt: str(item?.prompt, 240), options, answer };
    })
    .filter((item) => item.prompt && item.options.length >= 3 && item.options.includes(item.answer) && !gapRepeatsSentence(item));
}

async function verifiedQuestions(env: LearnEnv, base: Base, questions: LevelQuestion[]): Promise<LevelQuestion[]> {
  const listed = questions.map((q, id) => ({ id, prompt: q.prompt, options: q.options, answer: q.answer }));
  const prompt = `You are a strict native ${base.learningLanguage} examiner reviewing placement test items. Questions may be in ${base.nativeLanguage}.

For each item, put every option into the "___" gap (or answer the question with it) and read the result as a native speaker would.
An item is good only if ALL of these hold:
- With "answer" the sentence is fully correct and natural, with no repeated or missing word.
- With every other option the sentence is clearly wrong or means something else. No other option is also acceptable.
- The gap is a place where a native speaker really writes a word (e.g. Russian present tense has no «есть» in «Я студент.»).
- Spelling, accents and script are correct.
Reject anything doubtful.

Items:
${JSON.stringify(listed)}

Return ONLY valid JSON: { "good": [ids of good items] }`;
  const parsed = await askClaude(env, prompt, 600, PLAN_MODEL);
  if (!parsed || !Array.isArray(parsed.good)) return questions;
  const good = new Set(parsed.good.filter((id: unknown) => typeof id === "number"));
  return questions.filter((_, id) => good.has(id));
}

export async function handleLevelCheck(request: Request, env: LearnEnv): Promise<Response> {
  const read = await readBase(request);
  if (read instanceof Response) return read;
  const { base } = read;

  const prompt = `Make a placement check for ${base.learningLanguage}. The learner's native language is ${base.nativeLanguage}.

Exactly 24 multiple-choice questions, 4 per CEFR level: A1 ×4, A2 ×4, B1 ×4, B2 ×4, C1 ×4, C2 ×4.
The app asks them adaptively, one level block at a time, so each question must test only its own level.
- Calibrate every level to the reference description for this language: English Profile, Profile deutsch, Plan curricular del Instituto Cervantes, Beacco's référentiels for French, Profilo della lingua italiana, the ТРКИ lexical and grammar minimums for Russian, JLPT N5–N1 for Japanese, HSK 3.0 bands for Chinese, TOPIK 1–6 for Korean; for other languages the CEFR Companion Volume descriptors.
- Per level mix word-in-context gaps, grammar gaps, and questions about what a phrase or sentence means.
- A1: the most frequent words and the simplest forms. C2: idiom, register, nuance.
- "prompt": a ${base.learningLanguage} sentence with exactly one "___" for the gap, or a short ${base.nativeLanguage} question about a ${base.learningLanguage} phrase.
- The gap replaces the tested word or words completely. The rest of the sentence never repeats any part of the answer (wrong: «Если бы у меня было время, я ___ тебе помог.» with «помог бы»; right: «Если бы у меня было время, я ___ тебе.» with «помог бы»).
- 4 "options", exactly one correct "answer" (copied from options). Wrong options must be plausible for a learner one level below and clearly wrong for a native speaker.
- Check every item by putting each option into the gap: the answer must give a correct, natural sentence, and every other option must not. Never put a gap where a native speaker would write nothing (e.g. Russian «Я студент.» has no verb, so no gap for «есть» or «являюсь»).
- Correct spelling, accents and script.

Return ONLY valid JSON:
{ "questions": [ { "level": "A1", "prompt": "...", "options": ["...", "...", "...", "..."], "answer": "..." } ] }`;

  const parsed = (await askClaude(env, prompt, 4200, PLAN_MODEL)) ?? (await askClaude(env, prompt, 4200));
  if (!parsed) return fail("Upstream error");
  const checked = await verifiedQuestions(env, base, cleanQuestions(parsed.questions));
  const perLevel = new Map<string, number>();
  const questions = checked.filter((item) => {
    const count = perLevel.get(item.level) ?? 0;
    if (count >= 3) return false;
    perLevel.set(item.level, count + 1);
    return true;
  });
  const levels = [...perLevel.values()].filter((count) => count >= 2).length;
  if (questions.length < 12 || levels < 5) return fail("Upstream error");
  return json({ questions });
}
