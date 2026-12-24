import { createClient } from "@supabase/supabase-js";

// AI report: sirf server par chalta hai, taake Gemini ki key browser tak na pohanche.
// Zaroori env: NEXT_PUBLIC_SUPABASE_URL, NEXT_PUBLIC_SUPABASE_KEY, GEMINI_API_KEY.

// Vercel par function ko 60 second tak chalne do (photo + audio ke saath AI ko waqt lagta hai).
export const maxDuration = 60;

const GEMINI_BASE = process.env.GEMINI_BASE ?? "https://generativelanguage.googleapis.com/v1beta";
const MODELS = [process.env.GEMINI_MODEL, "gemini-3.8-flash", "gemini-flash-latest"].filter(Boolean) as string[];
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const recent = new Map<string, number[]>();
function tooMany(user: string) {
  const now = Date.now();
  const list = (recent.get(user) ?? []).filter((t) => now - t < 10 * 60_000);
  list.push(now);
  recent.set(user, list);
  return list.length > 6;
}

const fail = (status: number, error: string) => Response.json({ error }, { status });

const PROMPT = `Tum ek madadgaar ho jo khatre mein phanse shakhs ke ghar walon aur police ke liye saaf report likhta hai.
Neeche safar ki maloomat, photos aur audio ke tukre hain. Inhein dekh kar Roman Urdu mein report likho.
Har field ek ya do chhoti lines ho. "khulasa" mein 2-3 lines mein poori baat.

Usool, zaroor maano:
- Jo saaf nazar ya sunai na de, wahan "maloom nahi" likho. Andaza mat lagao.
- Kisi ki pehchan mat karo, naam ya qaumiyat mat batao, sirf hulya likho.
- Photo kaali ya dhundli ho to bas itna likho.
- Chhoti, saaf lines. Koi markdown, star ya heading symbol nahi.`;

const FIELDS: [string, string][] = [
  ["khulasa", "Khulasa"],
  ["waqt", "Waqt"],
  ["jagah", "Jagah"],
  ["kya_hua", "Kya hua"],
  ["suna_gaya", "Jo suna gaya"],
  ["log", "Kitne log"],
  ["hulya", "Hulya"],
  ["sawari", "Gaari ya bike"],
  ["hathyar", "Hathyar"],
  ["yaqeen", "Yaqeen"],
];
const SCHEMA = {
  type: "OBJECT",
  properties: Object.fromEntries(FIELDS.map(([k]) => [k, { type: "STRING" }])),
  required: FIELDS.map(([k]) => k),
};

/** JSON report ko saaf text bana do (copy/print ke liye), aur sections bhi wapas do. */
function shape(raw: string) {
  try {
    const obj = JSON.parse(raw) as Record<string, string>;
    const sections = FIELDS.map(([k, label]) => ({ label, text: String(obj[k] ?? "maloom nahi").trim() || "maloom nahi" }));
    return { sections, report: sections.map((x) => `${x.label}: ${x.text}`).join("\n") };
  } catch {
    return { sections: null, report: raw };
  }
}

export async function POST(request: Request) {
  const url = process.env.SUPABASE_URL ?? process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.SUPABASE_KEY ?? process.env.NEXT_PUBLIC_SUPABASE_KEY;
  const gemini = process.env.GEMINI_API_KEY;
  if (!url || !key || !gemini) {
    console.error("report: NEXT_PUBLIC_SUPABASE_URL, NEXT_PUBLIC_SUPABASE_KEY ya GEMINI_API_KEY set nahi");
    return fail(503, "AI report abhi dastiyab nahi. Thori dair baad koshish karein.");
  }

  const token = request.headers.get("authorization")?.replace(/^Bearer\s+/i, "");
  const body = await request.json().catch(() => null);
  const tripId = body?.trip;
  if (!token) return fail(401, "Login zaroori hai");
  if (typeof tripId !== "string" || !uuid.test(tripId)) return fail(400, "Ghalat safar");

  // User ke apne token se: database ki ijazat (RLS) khud tay karti hai ke wo kya dekh sakta hai.
  const db = createClient(url, key, { global: { headers: { Authorization: `Bearer ${token}` } }, auth: { persistSession: false } });
  const { data: who, error: authError } = await db.auth.getUser(token);
  if (authError || !who.user) return fail(401, "Login dobara karein");
  if (tooMany(who.user.id)) return fail(429, "Thori der baad dobara koshish karein");

  const { data: trip } = await db.from("trips").select("*").eq("id", tripId).maybeSingle();
  if (!trip) return fail(404, "Ye safar nahi mila");

  const [{ data: firstLoc }, { data: lastLoc }, { data: files }] = await Promise.all([
    db.from("locations").select("lat,lng,created_at").eq("trip_id", tripId).order("id").limit(1),
    db.from("locations").select("lat,lng,created_at").eq("trip_id", tripId).order("id", { ascending: false }).limit(1),
    db.from("evidence").select("kind,path,created_at").eq("trip_id", tripId).order("id", { ascending: false }).limit(60),
  ]);
  const photos = (files ?? []).filter((f) => f.kind === "photo").slice(0, 6);
  const clips = (files ?? []).filter((f) => f.kind === "audio").slice(0, 4);
  if (!photos.length && !clips.length) return fail(400, "Abhi koi photo ya audio nahi");

  const parts: object[] = [];
  const pk = (iso: string) => new Date(iso).toLocaleString("en-PK", { timeZone: "Asia/Karachi", dateStyle: "medium", timeStyle: "short" });
  const reasons: Record<string, string> = {
    secret: "khufia ishara", sos: "SOS", power_button: "power button SOS", power_menu: "phone band karne ki koshish",
    timer: "waqt guzar gaya", signal_lost: "raabta toot gaya", stolen: "phone chhin jane ki khabar", wrong_pin: "ghalat PIN", duress: "dabao wala PIN",
  };
  parts.push({
    text: `${PROMPT}

Safar:
Naam: ${trip.user_name}
Manzil: ${trip.destination || "nahi likhi"}
Alert ki wajah: ${reasons[trip.reason] ?? "maloom nahi"}
Alert ka waqt: ${trip.emergency_at ? pk(trip.emergency_at) : "maloom nahi"} (Pakistan)
Shuru ki jagah: ${firstLoc?.[0] ? `${firstLoc[0].lat}, ${firstLoc[0].lng}` : "maloom nahi"}
Aakhri jagah: ${lastLoc?.[0] ? `${lastLoc[0].lat}, ${lastLoc[0].lng} (${pk(lastLoc[0].created_at)})` : "maloom nahi"}
Saath: ${photos.length} photo, ${clips.length} audio tukre (har ek taqreeban 10 second).`,
  });

  for (const f of [...clips.reverse(), ...photos.reverse()]) {
    const { data: blob } = await db.storage.from("evidence").download(f.path);
    if (!blob) continue;
    const bytes = Buffer.from(await blob.arrayBuffer());
    parts.push({ text: `${f.kind === "photo" ? "Photo" : "Audio"} · ${pk(f.created_at)}` });
    parts.push({ inline_data: { mime_type: f.kind === "photo" ? "image/jpeg" : "audio/wav", data: bytes.toString("base64") } });
  }

  let lastError = "AI se jawab nahi aaya";
  // Gemini 3 mein maxOutputTokens ke andar "sochne" wale tokens bhi gine jate hain. Pehle 1200 ki had
  // thi, is liye report aadhi ya khali aati thi. Ab had bari hai aur sochna "low" par.
  const attempts = MODELS.flatMap((model) => [{ model, thinking: true }, { model, thinking: false }]);
  for (const { model, thinking } of attempts) {
    const generationConfig: Record<string, unknown> = {
      maxOutputTokens: 8192,
      responseMimeType: "application/json",
      responseSchema: SCHEMA,
      ...(thinking ? { thinkingConfig: { thinkingLevel: "low" } } : {}),
    };
    const res = await fetch(`${GEMINI_BASE}/models/${encodeURIComponent(model)}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": gemini },
      body: JSON.stringify({ contents: [{ role: "user", parts }], generationConfig }),
      signal: AbortSignal.timeout(55_000),
    }).catch((e) => new Response(JSON.stringify({ error: { message: String(e) } }), { status: 599 }));
    const out = await res.json().catch(() => ({}));
    if (res.ok) {
      const cand = out?.candidates?.[0];
      const text = cand?.content?.parts?.filter((p: { thought?: boolean }) => !p.thought)
        .map((p: { text?: string }) => p.text ?? "").join("").trim();
      if (text) return Response.json({ ...shape(text), model });
      lastError = cand?.finishReason === "SAFETY" ? "AI ne is saboot par report se inkar kiya" : "AI ne khali jawab diya";
      continue;
    }
    lastError = out?.error?.message ?? `AI error ${res.status}`;
    console.error(`report: ${model} (thinking=${thinking}) -> ${res.status}: ${lastError}`);
    if (res.status === 401 || res.status === 403 || res.status === 429) break; // key ya had ka masla: agla model bhi nahi chalega
  }
  if (/quota|rate|429/i.test(lastError)) return fail(429, "AI ki muft had poori ho gayi. Thori der baad dobara koshish karein.");
  if (/api key|permission|unauthorized|forbidden/i.test(lastError)) return fail(502, "AI ki key ghalat hai ya band hai. Vercel mein GEMINI_API_KEY check karein.");
  return fail(502, "Report abhi nahi ban saki. Thori dair baad dobara koshish karein.");
}
