interface AnalyticsDataset {
  writeDataPoint(point: { blobs?: string[]; doubles?: number[]; indexes?: string[] }): void;
}

const NAME = /^[a-z][a-z0-9_]{1,39}$/;
const MAX_EVENTS = 50;
const MAX_PROPS = 4;

function short(value: unknown, max = 40): string {
  if (typeof value !== "string" && typeof value !== "number" && typeof value !== "boolean") return "";
  return String(value).slice(0, max);
}

export async function handleEvents(request: Request, dataset: AnalyticsDataset | undefined): Promise<Response> {
  let body: any;
  try {
    body = await request.json();
  } catch {
    return new Response(JSON.stringify({ error: "Bad JSON" }), { status: 400, headers: { "Content-Type": "application/json" } });
  }

  const installID = short(body?.installID, 64);
  const events = Array.isArray(body?.events) ? body.events.slice(0, MAX_EVENTS) : [];
  if (!installID || events.length === 0) {
    return new Response(JSON.stringify({ ok: true, stored: 0 }), { headers: { "Content-Type": "application/json" } });
  }

  const appVersion = short(body.appVersion, 24);
  const locale = short(body.locale, 16);
  const build = short(body.build, 8);
  const os = short(body.os, 12);
  const country = short((request as any).cf?.country, 4);

  let stored = 0;
  for (const event of events) {
    const name = short(event?.name);
    if (!NAME.test(name)) continue;
    const props = event?.props && typeof event.props === "object" ? event.props : {};
    const pairs = Object.keys(props)
      .sort()
      .slice(0, MAX_PROPS)
      .map((key) => `${short(key, 20)}=${short(props[key])}`);
    while (pairs.length < MAX_PROPS) pairs.push("");
    const ts = typeof event?.ts === "number" ? event.ts : Date.now() / 1000;

    dataset?.writeDataPoint({
      indexes: [installID],
      blobs: [name, appVersion, locale, build, os, country, ...pairs],
      doubles: [ts],
    });
    stored++;
  }

  return new Response(JSON.stringify({ ok: true, stored: dataset ? stored : 0 }), {
    headers: { "Content-Type": "application/json" },
  });
}
