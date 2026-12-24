import { createClient } from "@supabase/supabase-js";

// AI report: sirf server par chalta hai, taake Gemini ki key browser tak na pohanche.
// Zaroori env: NEXT_PUBLIC_SUPABASE_URL, NEXT_PUBLIC_SUPABASE_KEY, GEMINI_API_KEY.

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
Neeche safar ki maloomat, photos aur audio ke tukre hain. Inhein dekh kar Roman Urdu mein report likho, isi tarteeb se:

Waqt:
Jagah:
Kya hua:
Jo suna gaya (audio ka khulasa, zaroori jumle quotes mein):
Kitne log lagte hain:
Hulya (kapre, helmet, rang):
Gaari ya bike (rang, qism, number plate agar saaf ho):
Hathyar ka zikr ya nazar aaya:
Yaqeen: (audio kitna saaf, photo kitni saaf)

Usool, zaroor maano:
- Jo saaf nazar ya sunai na de, wahan "maloom nahi" likho. Andaza mat lagao.
- Kisi ki pehchan mat karo, naam ya qaumiyat mat batao, sirf hulya likho.
- Photo kaali ya dhundli ho to bas itna likho.
- Chhoti, saaf lines. Koi markdown, star ya heading symbol nahi.`;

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
  for (const model of MODELS) {
    const res = await fetch(`${GEMINI_BASE}/models/${encodeURIComponent(model)}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": gemini },
      body: JSON.stringify({ contents: [{ role: "user", parts }], generationConfig: { temperature: 0.2, maxOutputTokens: 1200 } }),
      signal: AbortSignal.timeout(60_000),
    }).catch((e) => new Response(JSON.stringify({ error: { message: String(e) } }), { status: 599 }));
    const out = await res.json().catch(() => ({}));
    if (res.ok) {
      const text = out?.candidates?.[0]?.content?.parts?.map((p: { text?: string }) => p.text ?? "").join("").trim();
      if (text) return Response.json({ report: text, model });
      lastError = "AI ne khali jawab diya";
      break;
    }
    lastError = out?.error?.message ?? `AI error ${res.status}`;
    if (res.status !== 404) break; // model nahi mila to agla model; warna ruk jao
  }
  if (/quota|rate|429/i.test(lastError)) return fail(429, "AI ki muft had poori ho gayi. Thori der baad dobara koshish karein.");
  return fail(502, `Report nahi bani: ${lastError}`);
}
