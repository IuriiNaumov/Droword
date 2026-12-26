const TEAM_APP_ID = "587TJ8A7UX.com.droword";
const APP_STORE_SEARCH = "itms-apps://search.itunes.apple.com/WebObjects/MZSearch.woa/wa/search?media=software&term=Droword";

interface SharedWord {
  w: string;
  t?: string;
  y?: string;
  e?: string;
  x?: string;
  p?: string;
  f: string;
  n: string;
}

const COPY = {
  en: {
    title: "A word for you",
    lead: "A friend shared this word from Droword.",
    open: "Add to my dictionary",
    get: "Get Droword",
    hint: "Already have Droword? Tap “Add to my dictionary”. No app yet? Get it free, then open this link again.",
    broken: "This link looks broken. Ask your friend to share the word again.",
    listTitle: (count: number) => (count === 1 ? "1 word for you" : `${count} words for you`),
    listLead: "A friend shared these words from Droword.",
    listOpen: "Add them to my dictionary",
    listHint: "Already have Droword? Tap “Add them to my dictionary”. No app yet? Get it free, then open this link again.",
  },
  ru: {
    title: "Слово для тебя",
    lead: "Друг поделился этим словом из Droword.",
    open: "Добавить в мой словарь",
    get: "Скачать Droword",
    hint: "Droword уже есть? Нажми «Добавить в мой словарь». Ещё нет? Скачай бесплатно и открой ссылку снова.",
    broken: "Похоже, ссылка сломалась. Попроси друга поделиться словом ещё раз.",
    listTitle: (count: number) => `${count} ${ruWords(count)} для тебя`,
    listLead: "Друг поделился этими словами из Droword.",
    listOpen: "Добавить в мой словарь",
    listHint: "Droword уже есть? Нажми «Добавить в мой словарь». Ещё нет? Скачай бесплатно и открой ссылку снова.",
  },
};

function ruWords(count: number): string {
  const mod10 = count % 10;
  const mod100 = count % 100;
  if (mod10 === 1 && mod100 !== 11) return "слово";
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return "слова";
  return "слов";
}

function escapeHTML(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function clip(value: unknown, max: number): string | undefined {
  if (typeof value !== "string") return undefined;
  const trimmed = value.trim();
  if (!trimmed) return undefined;
  return trimmed.slice(0, max);
}

function decodeJSON(token: string, maxLength: number): any {
  if (token.length < 4 || token.length > maxLength || !/^[A-Za-z0-9_-]+$/.test(token)) return null;
  let base64 = token.replace(/-/g, "+").replace(/_/g, "/");
  while (base64.length % 4 !== 0) base64 += "=";
  const binary = atob(base64);
  const bytes = Uint8Array.from(binary, (c) => c.charCodeAt(0));
  return JSON.parse(new TextDecoder().decode(bytes));
}

interface SharedList {
  f: string;
  n: string;
  ws: { w: string; t?: string; p?: string; y?: string }[];
}

function decodeList(token: string): SharedList | null {
  try {
    const raw = decodeJSON(token, 12000);
    const f = clip(raw?.f, 40);
    const n = clip(raw?.n, 40);
    if (!f || !n || !Array.isArray(raw.ws)) return null;
    const ws = raw.ws
      .slice(0, 20)
      .map((item: any) => ({ w: clip(item?.w, 80), t: clip(item?.t, 200), p: clip(item?.p, 80), y: clip(item?.y, 40) }))
      .filter((item: { w?: string }) => item.w) as SharedList["ws"];
    return ws.length ? { f, n, ws } : null;
  } catch {
    return null;
  }
}

function decodeToken(token: string): SharedWord | null {
  try {
    const raw = decodeJSON(token, 3000);
    if (!raw) return null;
    const w = clip(raw.w, 80);
    const f = clip(raw.f, 40);
    const n = clip(raw.n, 40);
    if (!w || !f || !n) return null;
    return {
      w,
      f,
      n,
      t: clip(raw.t, 200),
      y: clip(raw.y, 40),
      e: clip(raw.e, 400),
      x: clip(raw.x, 400),
      p: clip(raw.p, 80),
    };
  } catch {
    return null;
  }
}

function pickCopy(request: Request) {
  const lang = (request.headers.get("Accept-Language") ?? "").toLowerCase();
  return lang.startsWith("ru") || lang.startsWith("uk") ? COPY.ru : COPY.en;
}

function page(body: string, title: string, description: string): Response {
  const html = `<!doctype html>
<html><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${escapeHTML(title)}</title>
<meta property="og:title" content="${escapeHTML(title)}">
<meta property="og:description" content="${escapeHTML(description)}">
<meta name="apple-itunes-app" content="app-name=Droword">
<style>
:root{color-scheme:light dark;--bg:#F5F4FA;--card:#fff;--text:#16151C;--muted:#6E6B7B;--accent:#7A5AF8;--gold:#E2A046}
@media (prefers-color-scheme:dark){:root{--bg:#15141C;--card:#23212E;--text:#F4F3F8;--muted:#A3A0B2;--accent:#8B6FFF}}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);font:16px/1.45 -apple-system,system-ui,sans-serif;display:flex;justify-content:center}
main{width:100%;max-width:440px;padding:40px 20px 32px}
.brand{color:var(--accent);font-weight:800;font-size:18px;margin-bottom:28px}
h1{font-size:30px;line-height:1.15;margin:0 0 6px;letter-spacing:-.4px}.lead{color:var(--muted);margin:0 0 24px}
.lang{color:var(--muted);font-size:14px;font-weight:500;margin-bottom:8px}
.card{background:var(--card);border-radius:22px;padding:20px}
.word{font-size:32px;font-weight:600;letter-spacing:-.3px}.sub{color:var(--muted);font-size:14px;margin-top:4px}
.tr{font-size:21px;font-weight:500;margin-top:10px}.ex{margin-top:10px}.ex b{color:var(--gold)}
.ex2{color:var(--muted);margin-top:10px;font-size:15px}
a.btn{display:block;text-align:center;text-decoration:none;font-weight:600;border-radius:16px;padding:15px;margin-top:12px}
.primary{background:var(--accent);color:#fff}.secondary{background:var(--card);color:var(--text)}
.list{padding:4px 20px}.row{padding:12px 0;border-top:1px solid rgba(127,127,127,.18)}.row:first-child{border-top:0}
.rw{font-size:19px;font-weight:600}.rt{color:var(--muted);font-size:15px;margin-top:2px}
.hint{color:var(--muted);font-size:13px;text-align:center;margin-top:16px}
</style></head><body><main>${body}</main></body></html>`;
  return new Response(html, {
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=3600",
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'; style-src 'unsafe-inline'",
    },
  });
}

function findWord(text: string, word: string): number {
  if (!word) return -1;
  const lower = text.toLowerCase();
  const needle = word.toLowerCase();
  const spaced = /\s/.test(text);
  let from = 0;
  while (true) {
    const index = lower.indexOf(needle, from);
    if (index < 0) return -1;
    const before = lower.slice(0, index);
    const after = lower.slice(index + needle.length);
    const letter = /[\p{L}\p{M}\p{N}]/u;
    if (!spaced || (!letter.test(Array.from(before).pop() ?? "") && !letter.test(Array.from(after)[0] ?? ""))) return index;
    from = index + 1;
  }
}

function highlight(example: string, word: string): string {
  const safe = escapeHTML(example);
  const target = escapeHTML(word);
  const index = findWord(safe, target);
  if (index < 0) return safe;
  return `${safe.slice(0, index)}<b>${safe.slice(index, index + target.length)}</b>${safe.slice(index + target.length)}`;
}

export function handleShareGet(request: Request, env: { APP_STORE_URL?: string }): Response | null {
  const url = new URL(request.url);

  if (url.pathname === "/.well-known/apple-app-site-association" || url.pathname === "/apple-app-site-association") {
    const body = {
      applinks: {
        details: [{ appIDs: [TEAM_APP_ID], components: [{ "/": "/w/*" }, { "/": "/l/*" }] }],
      },
    };
    return new Response(JSON.stringify(body), {
      headers: { "Content-Type": "application/json", "Cache-Control": "public, max-age=3600" },
    });
  }

  if (url.pathname.startsWith("/l/")) return listPage(request, url.pathname.slice(3), env);
  if (!url.pathname.startsWith("/w/")) return null;

  const copy = pickCopy(request);
  const token = url.pathname.slice(3);
  const word = decodeToken(token);
  const storeURL = env.APP_STORE_URL || APP_STORE_SEARCH;

  if (!word) {
    return page(
      `<div class="brand">droword</div><h1>${escapeHTML(copy.title)}</h1><p class="lead">${escapeHTML(copy.broken)}</p>
<a class="btn primary" href="${escapeHTML(storeURL)}">${escapeHTML(copy.get)}</a>`,
      "Droword",
      copy.broken,
    );
  }

  const meta = [word.p ? `[${word.p}]` : "", word.y ?? ""].filter(Boolean).join(" · ");
  const card = `<div class="lang">${escapeHTML(word.f)} → ${escapeHTML(word.n)}</div>
<div class="card">
<div class="word">${escapeHTML(word.w)}</div>
${meta ? `<div class="sub">${escapeHTML(meta)}</div>` : ""}
${word.t ? `<div class="tr">${escapeHTML(word.t)}</div>` : ""}
${word.e ? `<div class="ex">${highlight(word.e, word.w)}</div>` : ""}
${word.x ? `<div class="ex2">${escapeHTML(word.x)}</div>` : ""}
</div>`;

  const body = `<div class="brand">droword</div>
<h1>${escapeHTML(copy.title)}</h1><p class="lead">${escapeHTML(copy.lead)}</p>
${card}
<a class="btn primary" href="droword://word/${token}">${escapeHTML(copy.open)}</a>
<a class="btn secondary" href="${escapeHTML(storeURL)}">${escapeHTML(copy.get)}</a>
<p class="hint">${escapeHTML(copy.hint)}</p>`;

  const description = word.t ? `${word.w} — ${word.t}` : word.w;
  return page(body, `${word.w} · Droword`, description);
}

function listPage(request: Request, token: string, env: { APP_STORE_URL?: string }): Response {
  const copy = pickCopy(request);
  const list = decodeList(token);
  const storeURL = env.APP_STORE_URL || APP_STORE_SEARCH;

  if (!list) {
    return page(
      `<div class="brand">droword</div><h1>${escapeHTML(copy.title)}</h1><p class="lead">${escapeHTML(copy.broken)}</p>
<a class="btn primary" href="${escapeHTML(storeURL)}">${escapeHTML(copy.get)}</a>`,
      "Droword",
      copy.broken,
    );
  }

  const rows = list.ws
    .map((item) => {
      const meta = [item.p ? `[${item.p}]` : "", item.y ?? ""].filter(Boolean).join(" · ");
      return `<div class="row"><div class="rw">${escapeHTML(item.w)}</div>${meta ? `<div class="sub">${escapeHTML(meta)}</div>` : ""}${
        item.t ? `<div class="rt">${escapeHTML(item.t)}</div>` : ""
      }</div>`;
    })
    .join("");

  const title = copy.listTitle(list.ws.length);
  const body = `<div class="brand">droword</div>
<h1>${escapeHTML(title)}</h1><p class="lead">${escapeHTML(copy.listLead)}</p>
<div class="lang">${escapeHTML(list.f)} → ${escapeHTML(list.n)}</div>
<div class="card list">${rows}</div>
<a class="btn primary" href="droword://list/${token}">${escapeHTML(copy.listOpen)}</a>
<a class="btn secondary" href="${escapeHTML(storeURL)}">${escapeHTML(copy.get)}</a>
<p class="hint">${escapeHTML(copy.listHint)}</p>`;

  const description = list.ws.map((item) => item.w).slice(0, 6).join(", ");
  return page(body, `${title} · Droword`, description);
}
