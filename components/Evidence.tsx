"use client";

import { useEffect, useRef, useState } from "react";
import { ChevronLeft, ChevronRight, Pause, Play, X } from "lucide-react";
import { clock, type Evidence } from "@/lib/cloud";

export function Photos({ items }: { items: Evidence[] }) {
  const [at, setAt] = useState<number | null>(null);
  const move = (d: number) => setAt((i) => (i === null ? i : (i + d + items.length) % items.length));

  useEffect(() => {
    if (at === null) return;
    const key = (e: KeyboardEvent) => {
      if (e.key === "Escape") setAt(null);
      if (e.key === "ArrowRight") move(1);
      if (e.key === "ArrowLeft") move(-1);
    };
    window.addEventListener("keydown", key);
    return () => window.removeEventListener("keydown", key);
  });

  const big = at === null ? null : items[at];
  return (
    <>
      <div className="photos">
        {items.map((p, i) => (
          <button key={p.id} onClick={() => setAt(i)} aria-label={`Photo bari karein, ${clock(p.created_at)}`}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            {p.url ? <img src={p.url} alt="" loading="lazy" /> : <span className="skel" />}
            <span>{clock(p.created_at)}</span>
          </button>
        ))}
      </div>
      {big && (
        <div className="light" role="dialog" aria-modal="true" aria-label="Photo" onClick={() => setAt(null)}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={big.url} alt={`Photo, ${clock(big.created_at)}`} onClick={(e) => e.stopPropagation()} />
          <p>{clock(big.created_at)} · {at! + 1} / {items.length}</p>
          <button className="icon x" aria-label="Band karein" autoFocus><X size={20} /></button>
          <button className="icon l" aria-label="Pichli photo" onClick={(e) => { e.stopPropagation(); move(-1); }}><ChevronLeft size={22} /></button>
          <button className="icon r" aria-label="Agli photo" onClick={(e) => { e.stopPropagation(); move(1); }}><ChevronRight size={22} /></button>
        </div>
      )}
    </>
  );
}

/** 10 second ke tukre waqt ki tarteeb se. Ek khatam ho to agla khud chalta hai. */
export function Audio({ items }: { items: Evidence[] }) {
  const el = useRef<HTMLAudioElement>(null);
  const [now, setNow] = useState<number | null>(null);
  const [playing, setPlaying] = useState(false);
  const [done, setDone] = useState(0);
  const [error, setError] = useState(false);
  const list = [...items].sort((a, b) => a.id - b.id);

  function play(id: number) {
    const a = el.current, item = list.find((x) => x.id === id);
    if (!a || !item?.url) return;
    if (now === id) { if (a.paused) void a.play(); else a.pause(); return; }
    setNow(id);
    setDone(0);
    setError(false);
    a.src = item.url;
    a.play().catch(() => setError(true));
  }

  return (
    <div>
      <audio ref={el} onPlay={() => setPlaying(true)} onPause={() => setPlaying(false)} onError={() => setError(true)}
        onTimeUpdate={(e) => setDone(e.currentTarget.currentTime / (e.currentTarget.duration || 10))}
        onEnded={() => { const next = list[list.findIndex((x) => x.id === now) + 1]; if (next) play(next.id); else { setNow(null); setDone(0); } }} />
      {error && <p className="alertbox" role="alert">Ye awaaz nahi chali. Dobara koshish karein.</p>}
      <ul className="plain clips">
        {list.map((a, i) => {
          const on = now === a.id;
          return (
            <li key={a.id}>
              <button className="icon solid" onClick={() => play(a.id)} disabled={!a.url} aria-label={`${on && playing ? "Rokein" : "Sunein"}: tukra ${i + 1}, ${clock(a.created_at)}`}>
                {on && playing ? <Pause size={15} /> : <Play size={15} />}
              </button>
              <span className="track"><i style={{ width: on ? `${done * 100}%` : 0 }} /></span>
              <span className="num">{clock(a.created_at)}</span>
            </li>
          );
        })}
      </ul>
      {list.length > 1 && <p className="fine">Ek tukra khatam hote hi agla khud chalta hai.</p>}
    </div>
  );
}
