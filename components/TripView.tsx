"use client";

import { useCallback, useEffect, useState } from "react";
import dynamic from "next/dynamic";
import { clock, cloud, REASONS, type Evidence, type Point, type Trip } from "@/lib/cloud";

const TripMap = dynamic(() => import("@/components/TripMap"), { ssr: false });

export default function TripView({ trip, onChange }: { trip: Trip; onChange: () => void }) {
  const [points, setPoints] = useState<Point[]>([]);
  const [evidence, setEvidence] = useState<Evidence[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [now, setNow] = useState(() => Date.now());

  const loadPoints = useCallback(async () => {
    const { data } = await cloud().from("locations").select("*").eq("trip_id", trip.id).order("id", { ascending: false }).limit(1000);
    if (data) setPoints((data as Point[]).reverse());
  }, [trip.id]);

  const loadEvidence = useCallback(async () => {
    const { data } = await cloud().from("evidence").select("*").eq("trip_id", trip.id).order("id", { ascending: false }).limit(60);
    if (!data?.length) return;
    const { data: links } = await cloud().storage.from("evidence").createSignedUrls(data.map((e) => e.path), 3600);
    const byPath = new Map(links?.map((l) => [l.path, l.signedUrl]));
    // Purana link rakhein, warna chalti hui audio har dafa ruk jati hai.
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
    const { error } = await cloud().rpc("trigger_alert", { trip: trip.id, why: "stolen" });
    setError(error?.message ?? null);
    onChange();
  }

  const last = points.at(-1);
  const silent = Math.max(0, Math.round((now - Date.parse(trip.last_seen)) / 1000));
  const left = Math.round((Date.parse(trip.expires_at) - now) / 60000);
  const photos = evidence.filter((e) => e.kind === "photo");
  const audio = evidence.filter((e) => e.kind === "audio");

  return (
    <main className="detail">
      <section className={`banner ${trip.status}`} role="status">
        <h1>
          {trip.status === "emergency" && `${trip.user_name} khatre mein ho sakta hai`}
          {trip.status === "active" && `${trip.user_name} safar mein`}
          {trip.status === "ended" && `${trip.user_name} ka safar khatam`}
        </h1>
        <p>
          {trip.status === "emergency" && <>{trip.reason && REASONS[trip.reason]} ({clock(trip.emergency_at!)})</>}
          {trip.status === "active" && <>Manzil: {trip.destination || "nahi likhi"}. {left > 0 ? `${left} minute baqi.` : "Waqt poora ho gaya."}</>}
          {trip.status === "ended" && trip.ended_at && <>Sahi PIN se {clock(trip.ended_at)} par khatam hua.</>}
        </p>
        {trip.status === "active" && <button className="danger" onClick={stolen}>Phone chhin gaya</button>}
        {error && <p role="alert">Alert nahi gaya: {error}</p>}
      </section>

      <dl>
        <div><dt>Phone ki aakhri khabar</dt><dd>{trip.status === "ended" ? clock(trip.last_seen) : silent < 25 ? "Abhi, phone on hai" : `${silent} second pehle`}</dd></div>
        <div>
          <dt>Aakhri jagah</dt>
          <dd>{last ? <a href={`https://www.google.com/maps?q=${last.lat},${last.lng}`} target="_blank" rel="noreferrer">{last.lat.toFixed(5)}, {last.lng.toFixed(5)}</a> : "Abhi nahi mili"}</dd>
        </div>
        <div><dt>Saboot</dt><dd>{photos.length} photo, {audio.length} audio</dd></div>
      </dl>

      <TripMap points={points} alarm={trip.status === "emergency"} />

      {evidence.length > 0 && (
        <section>
          <h2>Saboot</h2>
          <div className="audio">
            {audio.map((a) => <div key={a.id}><small>{clock(a.created_at)}</small>{a.url && <audio controls preload="none" src={a.url} />}</div>)}
          </div>
          <div className="photos">
            {photos.map((p) => (
              <figure key={p.id}>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                {p.url && <a href={p.url} target="_blank" rel="noreferrer"><img src={p.url} alt={`Photo, ${clock(p.created_at)}`} /></a>}
                <figcaption>{clock(p.created_at)}</figcaption>
              </figure>
            ))}
          </div>
        </section>
      )}
    </main>
  );
}
