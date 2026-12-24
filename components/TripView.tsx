"use client";

import { useCallback, useEffect, useState } from "react";
import { cloud, explain, type Evidence, type Point, type Trip } from "@/lib/cloud";
import TripPanel, { type Tab } from "@/components/TripPanel";
import type { ReportResult } from "@/lib/report";

/** Asli data: location aur saboot live laata hai aur TripPanel ko deta hai. */
export default function TripView({ trip, mine, onChange, tab, setTab }: { trip: Trip; mine: boolean; onChange: () => void; tab: Tab; setTab: (t: Tab) => void }) {
  const [points, setPoints] = useState<Point[]>([]);
  const [evidence, setEvidence] = useState<Evidence[]>([]);
  const [report, setReport] = useState<ReportResult | null>(() => {
    try { return JSON.parse(sessionStorage.getItem(`report:${trip.id}`) ?? "null"); } catch { return null; }
  });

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

  const live = trip.status !== "ended";
  useEffect(() => {
    loadPoints();
    loadEvidence();
    if (!live) return;
    const filter = `trip_id=eq.${trip.id}`;
    const channel = cloud()
      .channel(`trip-${trip.id}`)
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "locations", filter }, loadPoints)
      .on("postgres_changes", { event: "INSERT", schema: "public", table: "evidence", filter }, loadEvidence)
      .subscribe();
    const poll = setInterval(() => { loadPoints(); loadEvidence(); }, 15_000);
    return () => { clearInterval(poll); cloud().removeChannel(channel); };
  }, [trip.id, trip.status, live, loadPoints, loadEvidence]);

  async function stolen() {
    const { error } = await cloud().rpc("trigger_alert", { trip: trip.id, why: "stolen" });
    onChange();
    return error ? explain(error.message) : null;
  }

  async function makeReport(): Promise<ReportResult> {
    const { data } = await cloud().auth.getSession();
    const res = await fetch("/api/report", {
      method: "POST",
      headers: { "content-type": "application/json", authorization: `Bearer ${data.session?.access_token}` },
      body: JSON.stringify({ trip: trip.id }),
    });
    const body = await res.json().catch(() => null);
    if (!res.ok || !body?.facts) throw new Error(body?.error ?? "Report nahi bani. Dobara koshish karein.");
    return body;
  }

  return (
    <TripPanel trip={trip} points={points} evidence={evidence} mine={mine} tab={tab} setTab={setTab} onStolen={stolen} makeReport={makeReport} report={report}
      onReport={(r) => { setReport(r); try { sessionStorage.setItem(`report:${trip.id}`, JSON.stringify(r)); } catch { /* jagah nahi */ } }} />
  );
}
