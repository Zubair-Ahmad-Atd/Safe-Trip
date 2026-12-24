"use client";

import { useEffect, useMemo, useState } from "react";
import { CircleHelp } from "lucide-react";
import Logo from "@/components/Logo";
import Tour, { useTour, type TourStep } from "@/components/Tour";
import TripPanel, { type Tab } from "@/components/TripPanel";
import type { Evidence, Point, Trip } from "@/lib/cloud";
import type { ReportResult } from "@/lib/report";

// Sab kuch farzi hai. Ye page cloud se baat nahi karta aur kisi ko alert nahi bhejta.
const PATH: [number, number][] = [
  [24.8609, 67.0561], [24.8615, 67.0594], [24.8621, 67.0628], [24.8628, 67.0662], [24.8638, 67.0696], [24.8649, 67.0729],
  [24.8661, 67.0762], [24.8674, 67.0795], [24.8688, 67.0827], [24.8703, 67.0859], [24.8719, 67.0891], [24.8736, 67.0922],
];
const STAGES = ["Safar jaari", "Alert laga", "Saboot aaya", "Khairiyat"] as const;

const REPORT: ReportResult = {
  facts: { naam: "Hamza (demo)", wajah: "Khufia ishara (3 tap)", waqt: "Demo", manzil: "Ghar", shuru: "24.86090, 67.05610", aakhri: "24.87030, 67.08590", photos: 3, audio: 2 },
  report: {
    khulasa: "Hamza ko raste mein bike par aaye logon ne roka. Us ne khamoshi se alert bheja.",
    kya_hua: "Ek bike qareeb aa kar ruki. Uske baad awaazein tez hui.",
    suna_gaya: ["Phone nikaalo"], kitne_log: "2", hulya: "Kaala helmet, grey kameez", gaari: "Laal bike, number plate maloom nahi", hathyar: "Maloom nahi", yaqeen: "Awaaz saaf, photo dhundli",
  },
  note: "Ye namoona report hai, AI ne nahi banayi.",
};

export default function Demo() {
  const [stage, setStage] = useState(0);
  const [tab, setTab] = useState<Tab>("haal");
  const [report, setReport] = useState<ReportResult | null>(null);
  const [n, setN] = useState(4);
  const [start, setStart] = useState(0);
  const tour = useTour("demo", start > 0);

  useEffect(() => { setStart(Date.now() - 9 * 60_000); }, []);
  useEffect(() => {
    if (stage === 3) return setN(PATH.length);
    const t = setInterval(() => setN((x) => Math.min(x + 1, 10)), 3000);
    return () => clearInterval(t);
  }, [stage]);

  const data = useMemo(() => {
    const at = (s: number) => new Date(start + s * 1000).toISOString();
    const points: Point[] = PATH.slice(0, n).map(([lat, lng], i) => ({ id: i, lat, lng, accuracy: 18, created_at: at(i * 50) }));
    const trip: Trip = {
      id: "demo", user_id: "demo", user_name: "Hamza", destination: "Ghar", status: stage === 0 ? "active" : stage === 3 ? "ended" : "emergency",
      reason: stage === 1 || stage === 2 ? "secret" : null, started_at: at(0), expires_at: at(30 * 60), last_seen: new Date().toISOString(),
      emergency_at: stage === 1 || stage === 2 ? at(460) : null, ended_at: stage === 3 ? new Date().toISOString() : null, battery: 78, pre_record: false,
    };
    const evidence: Evidence[] = stage === 2 ? [
      { id: 1, kind: "photo", path: "", url: "/demo/1.jpg", created_at: at(464) }, { id: 2, kind: "photo", path: "", url: "/demo/2.jpg", created_at: at(471) },
      { id: 3, kind: "photo", path: "", url: "/demo/3.jpg", created_at: at(478) },
      { id: 4, kind: "audio", path: "", url: "/demo/1.mp3", created_at: at(470) }, { id: 5, kind: "audio", path: "", url: "/demo/2.mp3", created_at: at(480) },
    ] : [];
    return { points, trip, evidence };
  }, [stage, n, start]);

  const go = (s: number, t: Tab = "haal") => { setStage(s); setTab(t); };
  const steps: TourStep[] = [
    { title: "Ye ghar wale ki screen hai", body: "Hamza raat ko ghar ja raha hai aur aap us par nazar rakh rahe hain. Sab data farzi hai, kisi ko alert nahi jata.", before: () => go(0) },
    { target: "map", title: "Live location", body: "Hamza ke phone se har 10 second mein nayi jagah aati hai. Koi call ya message ki zaroorat nahi.", before: () => go(0) },
    { target: "status", title: "Hamza ne 3 tap kiye", body: "Us ki screen kaali rahi, samne wale ko kuch pata nahi chala. Aap ke paas patti laal ho gayi, aur asal mein siren bhi bajta.", before: () => go(1) },
    { target: "tab-photo", title: "Photos khud aa gayin", body: "Aage aur peeche ke camera se. Photo dabayein to bari hoti hai.", before: () => go(2, "photo") },
    { target: "tab-audio", title: "Awaaz bhi", body: "10 second ke tukre. Phone chhin jaye tab bhi pehle wale mehfooz hain.", before: () => go(2, "audio") },
    { target: "tab-report", title: "Ek button, poori report", body: "AI saboot dekh kar likhta hai. Print karein ya WhatsApp par bhejein. Yahan namoona hai.", before: () => { go(2, "report"); setReport(REPORT); } },
    { target: "stages", title: "Ab khud azmayein", body: "In buttons se koi bhi halat dobara dekhein. Asli istemal ke liye app install karein.", before: () => go(2, "haal") },
  ];

  return (
    <div className="shell demo">
      <header className="nav app-nav">
        <a className="brand" href="/"><Logo size={24} /> <span>Nigehban</span> <em className="tag">Demo</em></a>
        <nav>
          <button className="btn" onClick={tour.start}><CircleHelp size={16} /> Guide</button>
          <a className="btn primary" href="/download">App lagayein</a>
        </nav>
      </header>
      <main className="stage">
        <div className="stages" data-tour="stages" role="group" aria-label="Demo ki halat">
          {STAGES.map((s, i) => <button key={s} aria-pressed={stage === i} onClick={() => go(i, i === 2 ? "photo" : "haal")}>{s}</button>)}
        </div>
        {start > 0 && (
          <TripPanel trip={data.trip} points={data.points} evidence={data.evidence} mine={false} tab={tab} setTab={setTab} report={report} onReport={setReport}
            onStolen={async () => { go(1); return null; }} makeReport={async () => { await new Promise((r) => setTimeout(r, 1200)); return REPORT; }} />
        )}
      </main>
      <Tour steps={steps} open={tour.open} onClose={tour.close} />
    </div>
  );
}
