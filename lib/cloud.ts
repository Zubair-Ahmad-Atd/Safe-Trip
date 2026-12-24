import { createClient, type SupabaseClient } from "@supabase/supabase-js";

export type Trip = {
  id: string;
  user_id: string;
  user_name: string;
  destination: string;
  status: "active" | "emergency" | "ended";
  reason: string | null;
  started_at: string;
  expires_at: string;
  last_seen: string;
  emergency_at: string | null;
  ended_at: string | null;
  battery: number | null;
  pre_record: boolean;
};
export type Person = {
  id: string;
  name: string;
  trip_id: string | null;
  status: Trip["status"] | null;
  reason: string | null;
  destination: string | null;
  last_seen: string | null;
  emergency_at: string | null;
  ended_at: string | null;
  battery: number | null;
  lat: number | null;
  lng: number | null;
};
export type Point = { id: number; lat: number; lng: number; accuracy: number | null; created_at: string };
export type Evidence = { id: number; kind: "photo" | "audio"; path: string; created_at: string; url?: string };

export const REASONS: Record<string, string> = {
  secret: "Khufia ishara diya gaya",
  sos: "SOS dabaya gaya",
  power_button: "Power button se SOS diya gaya",
  power_menu: "Phone band karne ki koshish hui",
  timer: "Pohanchne ka waqt guzar gaya, PIN nahi dala gaya",
  signal_lost: "Phone ka raabta toot gaya",
  stolen: "Phone chhin jane ki khabar di gayi",
  wrong_pin: "Baar baar ghalat PIN dala gaya",
  duress: "Dabao wala PIN dala gaya: koi majboor kar raha ho sakta hai",
};

// Cloud ki settings sirf environment se aati hain (Vercel > Settings > Environment Variables).
// Publishable key public hoti hai; data ki hifazat database ki RLS policies karti hain.
const URL = process.env.NEXT_PUBLIC_SUPABASE_URL;
const KEY = process.env.NEXT_PUBLIC_SUPABASE_KEY;
export const configured = !!(URL && KEY);

let client: SupabaseClient | null = null;
export function cloud(): SupabaseClient {
  if (!client) {
    if (!URL || !KEY) throw new Error("NEXT_PUBLIC_SUPABASE_URL aur NEXT_PUBLIC_SUPABASE_KEY set nahi");
    client = createClient(URL, KEY);
  }
  return client;
}

// APK isi website se milti hai (public/nigehban.apk).
export const APK_URL = process.env.NEXT_PUBLIC_APK_URL || "/nigehban.apk";

export const clock = (iso: string) =>
  new Date(iso).toLocaleTimeString("en-PK", { hour: "numeric", minute: "2-digit" });
export const when = (iso: string) =>
  new Date(iso).toLocaleString("en-PK", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" });

export function ago(iso: string, now = Date.now()) {
  const s = Math.max(0, Math.round((now - Date.parse(iso)) / 1000));
  if (s < 25) return "abhi";
  if (s < 90) return `${s} second pehle`;
  const m = Math.round(s / 60);
  if (m < 60) return `${m} minute pehle`;
  return when(iso);
}

/** Friendly Roman Urdu errors. */
export function explain(message: string) {
  const m = message.toLowerCase();
  if (m.includes("invalid login credentials")) return "Email ya password ghalat hai.";
  if (m.includes("already registered") || m.includes("already exists")) return "Is email se account pehle se bana hua hai. Login karein.";
  if (m.includes("email not confirmed")) return "Pehle apni email mein aaya tasdeeq ka link dabayein, phir login karein.";
  if (m.includes("rate limit") || m.includes("too many") || m.includes("security purposes")) return "Bohat jaldi jaldi koshish hui. Thori dair baad dobara karein.";
  if (m.includes("password") && (m.includes("weak") || m.includes("at least"))) return "Password kamzor hai. Kam az kam 8 harf, number ke saath rakhein.";
  if (m.includes("failed to fetch") || m.includes("network")) return "Internet se raabta nahi hua. Dobara koshish karein.";
  if (m.includes("jwt") || m.includes("refresh token")) return "Aap ka login khatam ho gaya. Dobara login karein.";
  // Hamare database ke paighaam Roman Urdu mein hain; angrezi technical error user ko nahi dikhate.
  if (/\b(the|error|failed|invalid|could|unable|unexpected|denied|violates|function|relation)\b/i.test(message)) return "Kuch ghalat ho gaya. Dobara koshish karein.";
  return message;
}
