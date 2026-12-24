"use client";

import { useCallback, useEffect, useState } from "react";
import dynamic from "next/dynamic";
import { ago, clock, cloud, REASONS, when, type Evidence, type Point, type Trip } from "@/lib/cloud";

const TripMap = dynamic(() => import("@/components/TripMap"), { ssr: false });

export default function TripView({ trip, mine, onChange }: { trip: Trip; mine: boolean; onChange: () => void }) {
  const [points, setPoints] = useState<Point[]>([]);
  const [evidence, setEvidence] = useState<Evidence[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [now, setNow] = useState(() => Date.now());

  const loadPoints = useCallback(async () => {
    const { data } = await cloud().from("locations").select("*").eq("trip_id", trip.id).order("id", { ascending: false }).limit(1000);
    if (data) setPoints((data as Point[]).reverse());
  }, [trip.id]);

  const loadEvidence = useCallback(async () => {
    const { data } = await cloud().from("evidence").select("*").eq("trip_id", trip.id).order("id", { ascending: false }).limit(80);
    if (!data?.length) return setEvidence([]);
    const { data: links } = await cloud().storage.from("evidence").createSignedUrls(data.map((e) => e.path), 3600);
    const byPath = new Map(links?.map((l) => [l.path, l.signedUrl]));
    setEvidence((old) => {
      const before = new Map(old.map((e) => [e.id, e.url]));
      return (data as Evidence[]).map((e) => ({ ...e, url: before.get(e.id) ?? byPath.get(e.path) ?? undefined }));
    });
  }, [trip.id]);

  useEffect(() => {
    loadPoints();
    loadEvidence();
    const filter = `trip_id=eq.${trip.id}`;
    const channel = cloud()
      .channel(`trip-${trip.id}`)
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "locations", filter }, loadPoints)
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "evidence", filter }, loadEvidence)
      .subscribe();
    const poll = setInterval(() => { loadPoints(); loadEvidence(); }, 15_000);
    const tick = setInterval(() => setNow(Date.now()), 1000);
    return () => {
      clearInterval(poll);
      clearInterval(tick);
      cloud().removeChannel(channel);
    };
  }, [trip.id, loadPoints, loadEvidence]);

  async function stolen() {
    if (!confirm(`Kya ${mine ? "aap ka" : trip.user_name + " ka"} phone chhin gaya hai? Sab ghar walon ko foran alert jayega.`)) return;
    const { error } = await cloud().rpc("trigger_alert", { trip: trip.id, why: "stolen" });
    setError(error?.message ?? null);
    onChange();
  }

  const last = points.at(-1);
  const left = Math.round((Date.parse(trip.expires_at) - now) / 60000);
  const photos = evidence.filter((e) => e.kind === "photo");
  const audio = evidence.filter((e) => e.kind === "audio");
  const name = mine ? "Aap" : trip.user_name;
  const showEvidence = mine || trip.emergency_at;

  return (
    <article className="detail">
      <section className={`banner ${trip.status}`} role="status">
        <div>
          <h1>
            {trip.status === "emergency" && `${trip.user_name} khatre mein ho sakte hain`}
            {trip.status === "active" && `${name} safar mein ${mine ? "hain" : "hain"}`}
            {trip.status === "ended" && `${name === "Aap" ? "Aap ka" : name + " ka"} safar khatam`}
          </h1>
          <p>
            {trip.status === "emergency" && <>{REASONS[trip.reason ?? ""] ?? "Khatra"} · {clock(trip.emergency_at!)}</>}
            {trip.status === "active" && <>Manzil: {trip.destination || "nahi likhi"} · {left > 0 ? `${left} minute baqi` : "Waqt poora ho gaya"}</>}
            {trip.status === "ended" && trip.ended_at && <>{trip.emergency_at ? "Alert laga tha. " : "Khairiyat se pohanche. "}{when(trip.ended_at)}</>}
          </p>
        </div>
        {trip.status === "active" && <button className="danger" onClick={stolen}>Phone chhin gaya</button>}
        {trip.status === "emergency" && (
          <div className="actions">
            <a className="btn light" href="tel:15">Police 15</a>
            {last && <a className="btn light" href={`https://www.google.com/maps?q=${last.lat},${last.lng}`} target="_blank" rel="noreferrer">Google Maps</a>}
          </div>
        )}
        {error && <p role="alert">Alert nahi gaya: {error}</p>}
      </section>

      <dl className="stats">
        <div><dt>Phone ki aakhri khabar</dt><dd>{trip.status === "ended" ? when(trip.last_seen) : ago(trip.last_seen, now)}</dd></div>
        <div><dt>Battery</dt><dd>{trip.battery != null ? `${trip.battery}%` : "Maloom nahi"}</dd></div>
        <div>
          <dt>Aakhri jagah</dt>
          <dd>{last ? <a href={`https://www.google.com/maps?q=${last.lat},${last.lng}`} target="_blank" rel="noreferrer">{last.lat.toFixed(5)}, {last.lng.toFixed(5)}</a> : "Abhi nahi mili"}</dd>
        </div>
        <div><dt>Saboot</dt><dd>{photos.length} photo · {audio.length} audio</dd></div>
      </dl>

      <TripMap points={points} alarm={trip.status === "emergency"} />

      {!showEvidence && trip.pre_record && (
        <p className="muted small">Is safar mein recording ho rahi hai, lekin ghar walon ko sirf alert lagne par nazar aati hai.</p>
      )}

      {showEvidence && trip.emergency_at && <Report trip={trip} count={evidence.length} />}

      {evidence.length > 0 && (
        <section className="card">
          <h2>Saboot</h2>
          {audio.length > 0 && (
            <div className="audio">
              {audio.map((a) => <div key={a.id}><small>{clock(a.created_at)}</small>{a.url && <audio controls preload="none" src={a.url} />}</div>)}
            </div>
          )}
          <div className="photos">
            {photos.map((p) => (
              <figure key={p.id}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                {p.url && <a href={p.url} target="_blank" rel="noreferrer"><img src={p.url} alt={`Photo, ${clock(p.created_at)}`} loading="lazy" /></a>}
                <figcaption>{clock(p.created_at)}</figcaption>
              </figure>
            ))}
          </div>
        </section>
      )}
    </article>
  );
}

function Report({ trip, count }: { trip: Trip; count: number }) {
  const [text, setText] = useState<string | null>(null);
  const [sections, setSections] = useState<{ label: string; text: string }[] | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function make() {
    setBusy(true);
    setError(null);
    const { data } = await cloud().auth.getSession();
    try {
      const res = await fetch("/api/report", {
        method: "POST",
        headers: { "content-type": "application/json", authorization: `Bearer ${data.session?.access_token}` },
        body: JSON.stringify({ trip: trip.id }),
      });
      const body = await res.json();
      if (!res.ok) throw new Error(body.error ?? "Report nahi bani");
      setText(body.report);
      setSections(body.sections ?? null);
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e));
    }
    setBusy(false);
  }

  return (
    <section className="card report">
      <div className="report-h">
        <h2>AI report</h2>
        <div className="row">
          {text && <button className="ghost dark" onClick={() => window.print()}>Print / PDF</button>}
          <button className="primary small" onClick={make} disabled={busy || count === 0}>{busy ? "Ban rahi hai..." : text ? "Dobara banayein" : "Report banayein"}</button>
        </div>
      </div>
      {count === 0 && !text && <p className="muted small">Photo ya audio aate hi report ban sakti hai.</p>}
      {error && <p className="error" role="alert">{error}</p>}
      {text && (
        <>
          {sections ? (
            <dl className="report-grid">
              {sections.map((x) => (
                <div key={x.label} className={x.label === "Khulasa" ? "wide" : ""}><dt>{x.label}</dt><dd>{x.text}</dd></div>
              ))}
            </dl>
          ) : (
            <pre className="report-text">{text}</pre>
          )}
          <p className="muted small">AI ne tayyar ki hai. Asli photos aur audio saath dekhein. Ye kisi ki pehchan nahi karti.</p>
        </>
      )}
    </section>
  );
}
