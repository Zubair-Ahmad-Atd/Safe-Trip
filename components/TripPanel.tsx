"use client";

import { useEffect, useState } from "react";
import dynamic from "next/dynamic";
import { AlertTriangle, BatteryMedium, Camera, Check, Clock, Flag, ListTree, MapPin, Mic, Navigation, Phone, PhoneOff, Sparkles } from "lucide-react";
import { ago, clock, REASONS, when, type Evidence, type Point, type Trip } from "@/lib/cloud";
import { Audio, Photos } from "@/components/Evidence";
import ReportPanel from "@/components/ReportPanel";
import type { ReportResult } from "@/lib/report";

const TripMap = dynamic(() => import("@/components/TripMap"), { ssr: false });

export type Tab = "haal" | "photo" | "audio" | "report";

type Props = {
  trip: Trip; points: Point[]; evidence: Evidence[]; mine: boolean; tab: Tab; setTab: (t: Tab) => void;
  onStolen: () => Promise<string | null>; makeReport: () => Promise<ReportResult>;
  report: ReportResult | null; onReport: (r: ReportResult) => void;
};

/** Ek safar ka poora manzar: upar haal, beech mein naqsha (hamesha samne), saath tabs mein saboot. */
export default function TripPanel({ trip, points, evidence, mine, tab, setTab, onStolen, makeReport, report, onReport }: Props) {
  const [now, setNow] = useState(() => Date.now());
  const [asking, setAsking] = useState(false);
  const [error, setError] = useState<string | null>(null);
  useEffect(() => { const t = setInterval(() => setNow(Date.now()), 1000); return () => clearInterval(t); }, []);

  const last = points.at(-1);
  const left = Math.round((Date.parse(trip.expires_at) - now) / 60000);
  const show = mine || !!trip.emergency_at;
  const photos = show ? evidence.filter((e) => e.kind === "photo") : [];
  const audio = show ? evidence.filter((e) => e.kind === "audio") : [];
  const name = mine ? "Aap" : trip.user_name;
  const maps = last ? `https://www.google.com/maps?q=${last.lat},${last.lng}` : null;

  const title = trip.status === "emergency" ? (mine ? "Aap ka alert jaari hai" : `${trip.user_name} khatre mein ho sakte hain`)
    : trip.status === "active" ? `${name} safar mein hain` : `${mine ? "Aap" : trip.user_name} ka safar khatam`;
  const line = trip.status === "emergency" ? `${REASONS[trip.reason ?? ""] ?? "Khatra"}, ${clock(trip.emergency_at!)}`
    : trip.status === "active" ? `${trip.destination || "Manzil nahi likhi"} · ${left > 0 ? `${left} minute baqi` : "waqt poora ho gaya"}`
      : `${trip.emergency_at ? "Alert laga tha" : "Khairiyat se pohanche"}${trip.ended_at ? `, ${when(trip.ended_at)}` : ""}`;

  const tabs: [Tab, string, typeof Mic, number | null][] = [
    ["haal", "Haal", ListTree, null], ["photo", "Photos", Camera, photos.length], ["audio", "Awaaz", Mic, audio.length], ["report", "AI report", Sparkles, null],
  ];
  const locked = !show ? "Photos aur awaaz sirf alert lagne par nazar aati hain. Abhi sab theek hai." : null;

  return (
    <article className={`trip ${trip.status}`}>
      <header className="status" data-tour="status" role="status">
        <span className="badge" aria-hidden>{trip.status === "emergency" ? <AlertTriangle size={18} /> : trip.status === "active" ? <Navigation size={18} /> : <Check size={18} />}</span>
        <div className="status-t"><h1>{title}</h1><p>{line}</p></div>
        <div className="status-a">
          {trip.status === "emergency" && <a className="btn inv" href="tel:15"><Phone size={16} /> Police 15</a>}
          {maps && <a className={`btn ${trip.status === "emergency" ? "ghosty" : ""}`} href={maps} target="_blank" rel="noreferrer"><MapPin size={16} /> Raasta</a>}
          {trip.status === "active" && <button className="btn risk" data-tour="stolen" onClick={() => setAsking(true)}><PhoneOff size={16} /> Phone chhin gaya</button>}
        </div>
      </header>
      {error && <p className="alertbox" role="alert">Alert nahi gaya: {error}</p>}

      <div className="split">
        <section className="mapbox" data-tour="map" aria-label="Naqsha">
          <TripMap points={points} alarm={trip.status === "emergency"} />
          {!last && <p className="mapnote">Location ka intezar hai</p>}
          <dl className="vitals" data-tour="vitals">
            <div><dt><Clock size={14} /> Aakhri khabar</dt><dd>{trip.status === "ended" ? when(trip.last_seen) : ago(trip.last_seen, now)}</dd></div>
            <div><dt><BatteryMedium size={14} /> Battery</dt><dd>{trip.battery != null ? `${trip.battery}%` : "Maloom nahi"}</dd></div>
          </dl>
        </section>

        <section className="side" data-tour="tabs">
          <div className="tabs" role="tablist" aria-label="Safar ki tafseel">
            {tabs.map(([k, t, I, n]) => (
              <button key={k} role="tab" id={`t-${k}`} aria-selected={tab === k} aria-controls="tabpane" data-tour={`tab-${k}`} onClick={() => setTab(k)}>
                <I size={15} /> {t}{n ? <b>{n}</b> : null}
              </button>
            ))}
          </div>
          <div className="tabpane" id="tabpane" role="tabpanel" aria-labelledby={`t-${tab}`}>
            {tab === "haal" && <Timeline trip={trip} points={points} photos={photos} audio={audio} go={setTab} />}
            {tab === "photo" && <div className="pane">{photos.length ? <Photos items={photos} /> : <Zero icon={<Camera size={22} />} text={locked ?? "Abhi koi photo nahi. Alert par yahan khud aayengi."} />}</div>}
            {tab === "audio" && <div className="pane">{audio.length ? <Audio items={audio} /> : <Zero icon={<Mic size={22} />} text={locked ?? "Abhi koi awaaz nahi. Alert par yahan khud aayegi."} />}</div>}
            {tab === "report" && (trip.emergency_at
              ? <ReportPanel count={photos.length + audio.length} make={makeReport} saved={report} onSaved={onReport} />
              : <div className="pane"><Zero icon={<Sparkles size={22} />} text="Report sirf us safar ki banti hai jis mein alert laga ho." /></div>)}
          </div>
        </section>
      </div>

      {asking && (
        <div className="veil" onClick={() => setAsking(false)}>
          <div className="modal" role="alertdialog" aria-modal="true" aria-labelledby="ask-t" onClick={(e) => e.stopPropagation()}>
            <h2 id="ask-t">{mine ? "Aap ka" : `${trip.user_name} ka`} phone chhin gaya hai?</h2>
            <p>Sab ghar walon ko foran alert jayega, aur phone photo aur awaaz bhejna shuru kar dega.</p>
            <div className="row end">
              <button className="btn" autoFocus onClick={() => setAsking(false)}>Nahi, wapas</button>
              <button className="btn danger" onClick={async () => { setAsking(false); setError(await onStolen()); }}>Haan, alert bhejein</button>
            </div>
          </div>
        </div>
      )}
    </article>
  );
}

function Zero({ icon, text }: { icon: React.ReactNode; text: string }) {
  return <div className="zero">{icon}<p>{text}</p></div>;
}

function Timeline({ trip, points, photos, audio, go }: { trip: Trip; points: Point[]; photos: Evidence[]; audio: Evidence[]; go: (t: Tab) => void }) {
  type Item = { at: string; icon: typeof Mic; title: string; sub?: string; tone?: string; tab?: Tab };
  const all = (l: Evidence[]) => [...l].sort((a, b) => a.id - b.id);
  const p = all(photos), a = all(audio);
  const list: Item[] = [{ at: trip.started_at, icon: Flag, title: "Safar shuru", sub: trip.destination || undefined }];
  if (points[0]) list.push({ at: points[0].created_at, icon: MapPin, title: "Pehli location mili" });
  if (trip.emergency_at) list.push({ at: trip.emergency_at, icon: AlertTriangle, title: "Alert laga", sub: REASONS[trip.reason ?? ""], tone: "bad" });
  if (p[0]) list.push({ at: p[0].created_at, icon: Camera, title: `${p.length} photo${trip.status === "emergency" ? ", aur aa rahi hain" : ""}`, sub: `Aakhri ${clock(p.at(-1)!.created_at)}`, tab: "photo" });
  if (a[0]) list.push({ at: a[0].created_at, icon: Mic, title: `${a.length} audio tukre`, sub: `Aakhri ${clock(a.at(-1)!.created_at)}`, tab: "audio" });
  if (trip.ended_at) list.push({ at: trip.ended_at, icon: Check, title: "PIN se safar khatam", tone: "good" });
  list.sort((x, y) => Date.parse(x.at) - Date.parse(y.at));

  return (
    <div className="pane">
      <ol className="line">
        {list.map((x, i) => (
          <li key={i} className={x.tone}>
            <span className="node"><x.icon size={14} /></span>
            <div><b>{x.title}</b>{x.sub && <small>{x.sub}</small>}{x.tab && <button className="link" onClick={() => go(x.tab!)}>Dekhein</button>}</div>
            <time className="num">{clock(x.at)}</time>
          </li>
        ))}
        {trip.status === "active" && <li className="live"><span className="node" /><div><b>Safar jaari hai</b><small>Har 10 second mein nayi location aati hai</small></div></li>}
        {trip.status === "emergency" && <li className="live bad"><span className="node" /><div><b>Live</b><small>Pehle unhein call karein. Jawab na mile to 15 par call karein.</small></div></li>}
      </ol>
    </div>
  );
}
