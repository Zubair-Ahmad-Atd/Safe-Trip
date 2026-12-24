import { createClient, type SupabaseClient } from "@supabase/supabase-js";

export type Trip = {
  id: string;
  user_id: string;
  user_name: string;
  destination: string;
  status: "active" | "emergency" | "ended";
  reason: keyof typeof REASONS | null;
  started_at: string;
  expires_at: string;
  last_seen: string;
  emergency_at: string | null;
  ended_at: string | null;
};
export type Point = { id: number; lat: number; lng: number; accuracy: number | null; created_at: string };
export type Evidence = { id: number; kind: "photo" | "audio"; path: string; created_at: string; url?: string };

export const REASONS = {
  secret: "Khufia ishara diya gaya",
  timer: "Waqt guzar gaya, PIN nahi dala gaya",
  signal_lost: "Phone ka signal band ho gaya",
  stolen: "\"Phone chhin gaya\" dabaya gaya",
  wrong_pin: "5 dafa ghalat PIN dala gaya",
};

const STORE = "safe-trip-cloud";

export function readConfig(): { url: string; key: string } | null {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_KEY;
  if (url && key) return { url, key };
  const saved = localStorage.getItem(STORE);
  return saved ? JSON.parse(saved) : null;
}

/** Returns an error message, or null once the values are saved. */
export function saveConfig(url: string, key: string): string | null {
  url = url.trim().replace(/\/+$/, "");
  key = key.trim();
  if (!/^https?:\/\/[^/]+$/.test(url)) return "Project URL aisa hota hai: https://abcd.supabase.co";
  if (key.startsWith("sb_secret_")) return "Ye secret key hai, ise kahin na dalein. Publishable key chahiye.";
  if (key.length < 20) return "Key poori paste nahi hui.";
  localStorage.setItem(STORE, JSON.stringify({ url, key }));
  return null;
}

export const clearConfig = () => localStorage.removeItem(STORE);

let client: SupabaseClient | null = null;
export function cloud(): SupabaseClient {
  if (!client) {
    const config = readConfig();
    if (!config) throw new Error("Cloud set nahi hai");
    client = createClient(config.url, config.key);
  }
  return client;
}

export const clock = (iso: string) =>
  new Date(iso).toLocaleTimeString("en-PK", { hour: "numeric", minute: "2-digit", second: "2-digit" });
