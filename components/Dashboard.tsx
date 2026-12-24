"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { ago, cloud, explain, REASONS, when, type Person, type Trip } from "@/lib/cloud";
import TripView from "@/components/TripView";
import Logo from "@/components/Logo";
import AccountMenu from "@/components/AccountMenu";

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

const ME = "me";

export default function Dashboard({ session }: { session: Session }) {
  const myId = session.user.id;
  const [people, setPeople] = useState<Person[]>();
  const [invites, setInvites] = useState<string[]>([]);
  const [myName, setMyName] = useState("");
  const [picked, setPicked] = useState<string>(ME);
  const [trips, setTrips] = useState<Trip[]>();
  const [tripId, setTripId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [linking, setLinking] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const known = useRef<Map<string, string> | null>(null);

  const loadPeople = useCallback(async () => {
    const [p, inv, me] = await Promise.all([
      cloud().rpc("my_people"),
      cloud().rpc("waiting_invites"),
      cloud().from("profiles").select("name").eq("id", myId).maybeSingle(),
    ]);
    if (p.error) {
      setError(explain(p.error.message));
      return [];
    }
    setError(null);
    const rows = p.data as Person[];
    setPeople(rows);
    setInvites((inv.data as string[]) ?? []);
    setMyName(me.data?.name ?? "");
    if (!known.current) {
      // Pehli dafa: jo khatre mein ho wo, warna jo safar mein ho, warna pehla shakhs.
      const first = rows.find((r) => r.status === "emergency") ?? rows.find((r) => r.status === "active") ?? rows[0];
      if (first) setPicked(first.id);
    }
    const fresh = known.current && rows.find((r) => r.trip_id && r.status === "emergency" && known.current!.get(r.trip_id) !== "emergency");
    known.current = new Map(rows.filter((r) => r.trip_id).map((r) => [r.trip_id!, r.status ?? ""]));
    if (fresh) {
      setPicked(fresh.id);
      setTripId(fresh.trip_id);
      siren();
      if ("Notification" in window && Notification.permission === "granted") {
        try {
          new Notification(`EMERGENCY: ${fresh.name}`, { body: `${REASONS[fresh.reason ?? ""] ?? "Khatra"}. Nigehban kholein.` });
        } catch {
          // Android Chrome is tarah ki notification nahi deta.
        }
      }
    }
    return rows;
  }, [myId]);

  const owner = picked === ME ? myId : picked;
  const loadTrips = useCallback(async () => {
    const { data, error } = await cloud().from("trips").select("*").eq("user_id", owner).order("started_at", { ascending: false }).limit(20);
    if (error) return setError(explain(error.message));
    setTrips(data as Trip[]);
  }, [owner]);

  useEffect(() => {
    loadPeople();
    const channel = cloud()
      .channel("dash")
      .on("postgres_changes", { event: "*", schema: "public", table: "trips" }, () => { loadPeople(); loadTrips(); })
      .subscribe();
    const timer = setInterval(() => { loadPeople(); loadTrips(); }, 10_000);
    return () => {
      clearInterval(timer);
      cloud().removeChannel(channel);
    };
  }, [loadPeople, loadTrips]);

  useEffect(() => {
    setTrips(undefined);
    loadTrips();
  }, [loadTrips]);

  // Email ke link mein ?code= ho to khud jorne ki koshish.
  useEffect(() => {
    const code = new URLSearchParams(location.search).get("code");
    if (!code) return;
    history.replaceState(null, "", location.pathname);
    link(code);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  async function link(code: string) {
    setLinking(true);
    const { data, error } = await cloud().rpc("link_contact", { invite: code });
    setLinking(false);
    if (error) return setToast(error.message);
    const rows = await loadPeople();
    const added = rows.find((r) => r.name === data);
    if (added) setPicked(added.id);
    setToast(`Aap ${data} ke nigehban ban gaye. Un ka safar baayein taraf nazar aayega.`);
  }

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 6000);
    return () => clearTimeout(t);
  }, [toast]);

  const trip = trips?.find((t) => t.id === tripId) ?? trips?.find((t) => t.status !== "ended") ?? trips?.[0];
  const alarm = people?.some((p) => p.status === "emergency");
  const pickedName = picked === ME ? "Aap" : people?.find((p) => p.id === picked)?.name ?? "";

  useEffect(() => {
    document.title = alarm ? "EMERGENCY · Nigehban" : "Nigehban";
  }, [alarm]);

  return (
    <div className="shell">
      <header className="top">
        <div className="logo"><Logo size={28} onDark /> <strong>Nigehban</strong></div>
        <span className="who">{myName || session.user.email}</span>
        <NotifyButton />
        <AccountMenu />
      </header>
      {toast && <div className="toast" role="status">{toast}</div>}
      {error && <p className="banner-error" role="alert">{error}</p>}
      <div className="columns">
        <aside>
          <CodeBox busy={linking} onLink={link} />
          {invites.map((who) => (
            <p key={who} className="invite">
              <b>{who}</b> ne aap ko add kiya hai. Email mein aaya code upar dalein.
            </p>
          ))}
          <h2 className="side-h">Jin ka aap khayal rakhte hain</h2>
          {people?.length === 0 && <p className="muted small">Abhi koi nahi. Jab koi aap ko Nigehban app mein add kare, us ka code upar dalein.</p>}
          <nav aria-label="Log">
            {people?.map((p) => (
              <button key={p.id} className={`person ${p.status ?? "none"}`} aria-current={picked === p.id} onClick={() => { setPicked(p.id); setTripId(null); }}>
                <span className="dot" aria-hidden />
                <span className="p-body">
                  <b>{p.name}</b>
                  <small>
                    {p.status === "emergency" ? REASONS[p.reason ?? ""] ?? "Khatra"
                      : p.status === "active" ? `Safar mein · ${ago(p.last_seen!)}`
                      : p.trip_id ? `Safar khatam · ${p.ended_at ? when(p.ended_at) : ""}` : "Abhi koi safar nahi"}
                  </small>
                </span>
              </button>
            ))}
            <button className="person me" aria-current={picked === ME} onClick={() => { setPicked(ME); setTripId(null); }}>
              <span className="dot" aria-hidden />
              <span className="p-body"><b>Mera apna safar</b><small>Aap ke safar aur saboot</small></span>
            </button>
          </nav>
        </aside>
        <section className="main">
          {trips && !trip && (
            <div className="card empty">
              <h1>{picked === ME ? "Aap ka abhi koi safar nahi" : `${pickedName} ka abhi koi safar nahi`}</h1>
              <p className="muted">
                {picked === ME
                  ? "Nigehban app mein safar shuru karein. Wo yahan khud nazar aayega."
                  : "Jab wo safar shuru karein ge, ye page khud update ho jayega. Khatre mein yahan laal alert aur awaaz aayegi."}
              </p>
            </div>
          )}
          {trip && <TripView key={trip.id} trip={trip} mine={trip.user_id === myId} onChange={() => { loadTrips(); loadPeople(); }} />}
          {trips && trips.length > 1 && (
            <details className="history">
              <summary>Pichle safar ({trips.length})</summary>
              <ul>
                {trips.map((t) => (
                  <li key={t.id}>
                    <button className={`hist ${t.status}`} aria-current={t.id === trip?.id} onClick={() => setTripId(t.id)}>
                      <span>{when(t.started_at)}</span>
                      <span>{t.destination || "Manzil nahi likhi"}</span>
                      <span className="hs">{t.status === "emergency" ? "Alert" : t.emergency_at ? "Alert laga tha" : t.status === "active" ? "Jaari" : "Khairiyat"}</span>
                    </button>
                  </li>
                ))}
              </ul>
            </details>
          )}
        </section>
      </div>
    </div>
  );
}

function CodeBox({ busy, onLink }: { busy: boolean; onLink: (code: string) => void }) {
  const [code, setCode] = useState("");
  return (
    <form
      className="codebox"
      onSubmit={(e) => {
        e.preventDefault();
        if (code.trim()) onLink(code);
        setCode("");
      }}
    >
      <label htmlFor="code">Kisi ka code dalein</label>
      <div className="row">
        <input id="code" value={code} onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="ABCD2345" maxLength={12} autoComplete="off" spellCheck={false} />
        <button className="primary small" disabled={busy || !code.trim()}>Jorein</button>
      </div>
    </form>
  );
}

function NotifyButton() {
  const [state, setState] = useState("granted");
  useEffect(() => { if ("Notification" in window) setState(Notification.permission); }, []);
  if (state !== "default") return null;
  return <button className="ghost" title="Emergency par notification bhejein" onClick={async () => setState(await Notification.requestPermission())}>Alert on karein</button>;
}
