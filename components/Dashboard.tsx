"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { ago, cloud, explain, REASONS, when, type Person, type Trip } from "@/lib/cloud";
import { BellRing, CircleHelp, Eye, History, KeyRound, Plus, Smartphone, User } from "lucide-react";
import TripView from "@/components/TripView";
import type { Tab } from "@/components/TripPanel";
import Tour, { useTour, type TourStep } from "@/components/Tour";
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
  const [tab, setTab] = useState<Tab>("haal");
  const [adding, setAdding] = useState(false);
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
      setTab("haal");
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
    if (error) return setToast(explain(error.message));
    const rows = await loadPeople();
    const added = rows.find((r) => r.name === data);
    setAdding(false);
    if (added) { setPicked(added.id); setTripId(null); }
    setToast(`Aap ${data} ke nigehban ban gaye. Un ka safar ab yahan nazar aayega.`);
  }

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 6000);
    return () => clearTimeout(t);
  }, [toast]);

  const trip = trips?.find((t) => t.id === tripId) ?? trips?.find((t) => t.status !== "ended") ?? trips?.[0];
  const alarm = people?.some((p) => p.status === "emergency");
  const pickedName = picked === ME ? "Aap" : people?.find((p) => p.id === picked)?.name ?? "";
  // Bilkul naya user: na kisi ka nigehban, na apna koi safar.
  const fresh = people?.length === 0 && trips?.length === 0;

  useEffect(() => {
    document.title = alarm ? "EMERGENCY · Nigehban" : "Nigehban";
  }, [alarm]);

  const tour = useTour(trip ? "safar" : "shuru", !!people && !!trips);
  const steps: TourStep[] = trip ? [
    { target: "people", title: "Jin par aap ki nazar hai", body: "Har shakhs ka taza haal yahan hai. Hara nishan: safar mein. Laal: alert. Naam dabayein to un ka safar khul jata hai." },
    { target: "status", title: "Ek nazar mein haal", body: "Sab theek hai ya khatra, aur kyun. Alert par ye patti laal ho jati hai, siren bajta hai aur Police 15 ka button aata hai." },
    { target: "map", title: "Live location", body: "Phone har 10 second mein apni jagah bhejta hai. Naqsha hamesha samne rehta hai, chahe aap kuch bhi khol lein." },
    { target: "tab-photo", title: "Photos aur awaaz", body: "Alert lagte hi phone khud photo aur 10 second ke audio bhejta hai. Phone chhin jaye tab bhi ye yahan mehfooz hain.", before: () => setTab("photo") },
    { target: "tab-report", title: "AI report", body: "Ek button se saaf report: kya hua, hulya, gaari. Print karein ya WhatsApp par bhejein.", before: () => setTab("report") },
    { target: "code", title: "Kisi aur ko jorna hai?", body: "Wo app mein aap ko add karein ge to 8 harf ka code milega. Wo code yahan dalein.", before: () => setTab("haal") },
  ] : [
    { title: "Nigehban mein khush aamdeed", body: "Do log hote hain: safar karne wala (app par) aur ghar wala (yahan ya app par). Aaiye dekhein aap ko kya karna hai." },
    { target: "guard", title: "Aap ghar wale hain?", body: "Safar karne wala app mein aap ko add karta hai aur 8 harf ka code bhejta hai. Wo code yahan dalein, bas." },
    { target: "traveller", title: "Aap safar karte hain?", body: "Safar phone ki app se shuru hota hai. App lagayein aur isi email se login karein." },
    { target: "demo", title: "Bina khatre ke azmayein", body: "Demo mein farzi safar par dekhein ke alert, photos, awaaz aur report kaise aate hain." },
    { target: "alerts", title: "Alert ki ijazat dein", body: "Browser notification on karein, taake doosre tab mein hon tab bhi khabar mile." },
  ];

  function pick(id: string) { setPicked(id); setTripId(null); setTab("haal"); }

  return (
    <div className={`shell ${alarm ? "alarm" : ""}`}>
      <header className="nav app-nav">
        <a className="brand" href="/"><Logo size={24} /> <span>Nigehban</span></a>
        <nav>
          <NotifyButton />
          <button className="btn" onClick={tour.start}><CircleHelp size={16} /> Guide</button>
          <AccountMenu name={myName || session.user.email || ""} />
        </nav>
      </header>
      {toast && <div className="toast" role="status">{toast}</div>}
      {error && <p className="alertbox bar" role="alert">{error}</p>}

      <aside className="people" data-tour="people" aria-label="Log">
        <h2>Main nazar rakhta hoon</h2>
        <div className="people-l">
          {!people && <><span className="skel" /><span className="skel w80" /></>}
          {people?.map((p) => (
            <button key={p.id} className={`person ${p.status ?? "none"}`} aria-current={picked === p.id} onClick={() => pick(p.id)}>
              <span className="face">{p.name.slice(0, 1).toUpperCase()}<i /></span>
              <span className="who">
                <b>{p.name}</b>
                <small>{p.status === "emergency" ? "Alert: khatra" : p.status === "active" ? `Safar mein, ${ago(p.last_seen!)}` : p.trip_id ? "Safar khatam" : "Koi safar nahi"}</small>
              </span>
            </button>
          ))}
          <button className="person add" data-tour="code" onClick={() => setAdding(true)}><span className="face"><Plus size={16} /></span><span className="who"><b>Code dalein</b><small>Kisi ka khayal rakhein</small></span></button>
        </div>
        <h2 className="mine-h">Mera safar</h2>
        <button className="person" aria-current={picked === ME} onClick={() => pick(ME)}>
          <span className="face"><User size={16} /></span><span className="who"><b>Mera apna</b><small>Aap ke safar aur saboot</small></span>
        </button>
      </aside>

      <main className="stage">
        {invites.map((who) => (
          <p key={who} className="alertbox amberbox"><b>{who}</b> ne aap ko add kiya hai. Un se 8 harf ka code lein. <button className="link" onClick={() => setAdding(true)}>Code dalein</button></p>
        ))}
        {!trips && <div className="card"><span className="skel" /><span className="skel w80" /><span className="skel w60" /></div>}
        {fresh && (
          <div className="welcome">
            <h1>Aap yahan kis liye hain?</h1>
            <p>Ek raasta chunein. Dono bhi kar sakte hain.</p>
            <div className="paths">
              <section data-tour="guard">
                <Eye size={20} /><h2>Kisi ka khayal rakhna hai</h2>
                <p>Safar karne wala aap ko app se 8 harf ka code bhejta hai. Wo yahan likhein.</p>
                <CodeForm busy={linking} onLink={link} id="code-home" />
              </section>
              <section data-tour="traveller">
                <Smartphone size={20} /><h2>Main khud safar karta hoon</h2>
                <p>App lagayein, isi email se login karein, aur ghar walon ko jorein.</p>
                <a className="btn primary" href="/download">App install karein</a>
              </section>
            </div>
            <p className="fine" data-tour="demo">Pehle dekhna hai ke kaise chalta hai? <a href="/demo">Demo kholein</a></p>
          </div>
        )}
        {!fresh && trips && !trip && (
          <div className="zero big">
            <History size={22} />
            <h3>{picked === ME ? "Aap ka abhi koi safar nahi" : `${pickedName} ka abhi koi safar nahi`}</h3>
            <p>{picked === ME ? "App mein safar shuru karein, wo yahan khud nazar aayega." : "Jab wo safar shuru karein ge, ye page khud update hoga. Khatre mein laal alert aur siren aayega."}</p>
            {picked === ME && <a className="btn" href="/download">App install karein</a>}
          </div>
        )}
        {trip && <TripView key={trip.id} trip={trip} mine={trip.user_id === myId} tab={tab} setTab={setTab} onChange={() => { loadTrips(); loadPeople(); }} />}
        {trips && trips.length > 1 && trip && (
          <label className="history"><History size={15} /> Pichle safar
            <select value={trip.id} onChange={(e) => { setTripId(e.target.value); setTab("haal"); }}>
              {trips.map((t) => <option key={t.id} value={t.id}>{when(t.started_at)} · {t.destination || "Manzil nahi likhi"} · {t.status === "emergency" ? "Alert" : t.emergency_at ? "Alert laga tha" : t.status === "active" ? "Jaari" : "Khairiyat"}</option>)}
            </select>
          </label>
        )}
      </main>

      {adding && (
        <div className="veil" onClick={() => setAdding(false)}>
          <div className="modal" role="dialog" aria-modal="true" aria-labelledby="add-t" onClick={(e) => e.stopPropagation()}>
            <KeyRound size={20} /><h2 id="add-t">Kisi ka code dalein</h2>
            <p>Code unhein app mein milta hai: Afrad &gt; Mujhe dekhte hain &gt; Nigehban add karein.</p>
            <CodeForm busy={linking} onLink={link} id="code-modal" focus />
            <button className="btn ghosted" onClick={() => setAdding(false)}>Wapas</button>
          </div>
        </div>
      )}
      <Tour steps={steps} open={tour.open} onClose={tour.close} />
    </div>
  );
}

function CodeForm({ busy, onLink, id, focus }: { busy: boolean; onLink: (code: string) => void; id: string; focus?: boolean }) {
  const [code, setCode] = useState("");
  return (
    <form className="codeform" onSubmit={(e) => { e.preventDefault(); if (code.trim()) onLink(code); }}>
      <label htmlFor={id} className="sr">8 harf ka code</label>
      <input id={id} value={code} autoFocus={focus} onChange={(e) => setCode(e.target.value.toUpperCase())} placeholder="ABCD2345" maxLength={12} autoComplete="off" spellCheck={false} />
      <button className="btn primary" disabled={busy || !code.trim()}>{busy ? "Jor raha hai" : "Jorein"}</button>
    </form>
  );
}

function NotifyButton() {
  const [state, setState] = useState("granted");
  useEffect(() => { if ("Notification" in window) setState(Notification.permission); }, []);
  if (state !== "default") return null;
  return <button className="btn" data-tour="alerts" title="Khatre par browser notification" onClick={async () => setState(await Notification.requestPermission())}><BellRing size={16} /> <span className="hide-s">Alert on karein</span></button>;
}
