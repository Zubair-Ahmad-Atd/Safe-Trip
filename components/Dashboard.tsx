"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { clock, cloud, type Trip } from "@/lib/cloud";
import TripView from "@/components/TripView";

const LABEL = { active: "Safar jaari", emergency: "EMERGENCY", ended: "Khatam" };

function siren() {
  try {
    const audio = new AudioContext();
    const tone = audio.createOscillator();
    const volume = audio.createGain();
    volume.gain.value = 0.2;
    tone.connect(volume).connect(audio.destination);
    for (let i = 0; i < 8; i++) tone.frequency.setValueAtTime(i % 2 ? 660 : 990, audio.currentTime + i * 0.25);
    tone.start();
    tone.stop(audio.currentTime + 2);
  } catch {
    // Browser ne awaaz ki ijazat nahi di; laal screen phir bhi dikhti hai.
  }
}

export default function Dashboard({ session }: { session: Session }) {
  const [trips, setTrips] = useState<Trip[]>();
  const [picked, setPicked] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const known = useRef<Map<string, string> | null>(null);

  const load = useCallback(async () => {
    const { data, error } = await cloud().from("trips").select("*").order("started_at", { ascending: false }).limit(30);
    if (error) {
      setError(error.message);
      return;
    }
    setError(null);
    const rows = data as Trip[];
    const fresh = known.current && rows.find((t) => t.status === "emergency" && known.current!.get(t.id) !== "emergency");
    known.current = new Map(rows.map((t) => [t.id, t.status]));
    setTrips(rows);
    if (fresh) {
      setPicked(fresh.id);
      siren();
      if ("Notification" in window && Notification.permission === "granted") {
        try {
          new Notification(`EMERGENCY: ${fresh.user_name}`, { body: "Safe Trip kholein, live location aa rahi hai." });
        } catch {
          // Android Chrome is tarah ki notification nahi deta.
        }
      }
    }
  }, []);

  useEffect(() => {
    load();
    const channel = cloud()
      .channel("trips")
      .on("postgres_changes", { event: "*", schema: "public", table: "trips" }, load)
      .subscribe();
    const timer = setInterval(load, 10_000); // live connection toot jaye to bhi
    return () => {
      clearInterval(timer);
      cloud().removeChannel(channel);
    };
  }, [load]);

  const rank = { emergency: 0, active: 1, ended: 2 };
  const list = [...(trips ?? [])].sort((a, b) => rank[a.status] - rank[b.status]);
  const trip = list.find((t) => t.id === picked) ?? list[0];
  const alarm = list.some((t) => t.status === "emergency");

  useEffect(() => {
    document.title = alarm ? "EMERGENCY - Safe Trip" : "Safe Trip";
  }, [alarm]);

  return (
    <div className="shell">
      <header>
        <strong>Safe Trip</strong>
        <span className="muted">{session.user.email}</span>
        <NotifyButton />
        <button onClick={() => cloud().auth.signOut()}>Logout</button>
      </header>
      {error && <p className="error" role="alert">Cloud se jawab nahi mila: {error}</p>}
      {trips && !trip && (
        <main className="card">
          <h1>Abhi koi safar nahi</h1>
          <p>App mein safar shuru karein, ya jis ka safar dekhna hai us se kahein ke app mein <b>{session.user.email}</b> ko ghar wala add kare. Ye page khud update ho jayega.</p>
        </main>
      )}
      {trip && (
        <div className="columns">
          <nav aria-label="Safar">
            {list.map((t) => (
              <button key={t.id} className={`trip ${t.status}`} aria-current={t.id === trip.id} onClick={() => setPicked(t.id)}>
                <b>{t.user_name}</b>
                <span>{t.destination || "Manzil nahi likhi"}</span>
                <small>{LABEL[t.status]}, {clock(t.started_at)}</small>
              </button>
            ))}
          </nav>
          <TripView key={trip.id} trip={trip} onChange={load} />
        </div>
      )}
    </div>
  );
}

function NotifyButton() {
  const [state, setState] = useState("granted");
  useEffect(() => { if ("Notification" in window) setState(Notification.permission); }, []);
  if (state !== "default") return null;
  return <button onClick={async () => setState(await Notification.requestPermission())} title="Emergency par notification bhejein">Alert on karein</button>;
}
