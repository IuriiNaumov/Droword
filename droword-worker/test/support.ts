export type Reply = unknown | ((prompt: string) => unknown);

export const calls: { model: string; prompt: string }[] = [];

export function fakeClaude(replies: Reply[]) {
  calls.length = 0;
  const queue = [...replies];
  (globalThis as any).fetch = async (_url: string, init: { body: string }) => {
    const body = JSON.parse(init.body);
    const prompt = body.messages[0].content as string;
    calls.push({ model: body.model, prompt });
    const next = queue.length ? queue.shift() : null;
    const value = typeof next === "function" ? (next as (p: string) => unknown)(prompt) : next;
    if (value === null) return new Response("upstream", { status: 500 });
    const text = typeof value === "string" ? value : JSON.stringify(value);
    return new Response(JSON.stringify({ content: [{ type: "text", text }] }), { status: 200 });
  };
}

export function fakeCache() {
  const store = new Map<string, Response>();
  (globalThis as any).caches = {
    default: {
      async match(request: Request) {
        const hit = store.get(request.url);
        return hit ? hit.clone() : undefined;
      },
      async put(request: Request, response: Response) {
        store.set(request.url, response.clone());
      },
    },
  };
  return store;
}

export function post(path: string, body: unknown): Request {
  return new Request(`https://example.test${path}`, {
    method: "POST",
    headers: { "Content-Type": "application/json", "CF-Connecting-IP": "203.0.113.7" },
    body: JSON.stringify(body),
  });
}

export const env = { ANTHROPIC_API_KEY: "test" };
