"use client";

import { useState } from "react";
import { Check, Copy, Printer, RefreshCw, Share2, Sparkles } from "lucide-react";
import { asText, FIELDS, type ReportResult } from "@/lib/report";

export default function ReportPanel({ count, make, saved, onSaved }: {
  count: number; make: () => Promise<ReportResult>; saved: ReportResult | null; onSaved: (r: ReportResult) => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [copied, setCopied] = useState(false);

  async function run() {
    setBusy(true);
    setError(null);
    try { onSaved(await make()); } catch (e) { setError(e instanceof Error ? e.message : "Report nahi bani"); }
    setBusy(false);
  }

  if (busy) {
    return (
      <div className="pane" role="status">
        <p className="working"><RefreshCw size={16} className="spin" /> Photos aur awaaz dekhi ja rahi hai. 10 se 40 second lagte hain.</p>
        <div className="skel" /><div className="skel w80" /><div className="skel w60" />
      </div>
    );
  }
  if (!saved) {
    return (
      <div className="pane zero">
        <Sparkles size={22} />
        <h3>Saboot ki saaf report</h3>
        <p>AI photos aur awaaz dekh kar likhta hai ke kya hua, kitne log thay, hulya aur gaari. Police ya ghar walon ko dein.</p>
        {error && <p className="alertbox" role="alert">{error}</p>}
        <button className="btn primary" onClick={run}>Report banayein</button>
        {count === 0 && <p className="fine">Abhi photo ya audio nahi aayi, is liye sirf bunyadi maloomat aayegi.</p>}
      </div>
    );
  }

  const { report, facts, note } = saved;
  const words = asText(saved);
  return (
    <div className="pane report">
      <div className="row wrap report-act">
        <button className="btn sm" onClick={() => window.print()}><Printer size={15} /> Print</button>
        <button className="btn sm" onClick={() => navigator.clipboard.writeText(words).then(() => { setCopied(true); setTimeout(() => setCopied(false), 2000); })}>
          {copied ? <Check size={15} /> : <Copy size={15} />} {copied ? "Copy ho gayi" : "Copy"}
        </button>
        <a className="btn sm" href={`https://wa.me/?text=${encodeURIComponent(words)}`} target="_blank" rel="noreferrer"><Share2 size={15} /> WhatsApp</a>
        <button className="icon push" onClick={run} aria-label="Report dobara banayein" title="Dobara banayein"><RefreshCw size={16} /></button>
      </div>
      {error && <p className="alertbox" role="alert">{error}</p>}
      {note && <p className="alertbox amberbox">{note}</p>}
      <h2 className="print-only">Nigehban report</h2>
      {report && <p className="khulasa">{report.khulasa}</p>}
      <dl className="facts">
        <div><dt>Naam</dt><dd>{facts.naam}</dd></div>
        <div><dt>Alert</dt><dd>{facts.wajah}</dd></div>
        <div><dt>Waqt</dt><dd>{facts.waqt}</dd></div>
        <div><dt>Aakhri jagah</dt><dd>{facts.aakhri}</dd></div>
        {report && FIELDS.map(([k, t]) => {
          const v = report[k];
          return <div key={k}><dt>{t}</dt><dd>{Array.isArray(v) ? (v.length ? v.map((x, i) => <q key={i}>{x}</q>) : "Kuch saaf nahi suna gaya") : v}</dd></div>;
        })}
      </dl>
      {report && <p className="fine">AI ne tayyar ki hai, ghalti ho sakti hai. Asli photos aur audio saath dekhein. Ye kisi ki pehchan nahi karti.</p>}
    </div>
  );
}
