"use client";

import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { X } from "lucide-react";

export type TourStep = { target?: string; title: string; body: string; before?: () => void };

/** Screen par nazar aane wala hissa (mobile aur desktop par alag ho sakta hai). */
const find = (target?: string) =>
  target ? [...document.querySelectorAll<HTMLElement>(`[data-tour="${target}"]`)].find((e) => e.getClientRects().length > 0) ?? null : null;

export default function Tour({ steps, open, onClose }: { steps: TourStep[]; open: boolean; onClose: () => void }) {
  const [i, setI] = useState(0);
  const [box, setBox] = useState<DOMRect | null>(null);
  const [size, setSize] = useState({ w: 340, h: 190 });
  const card = useRef<HTMLDivElement>(null);
  const list = useRef(steps);
  list.current = steps;
  const step = steps[i];

  const place = useCallback(() => {
    setBox(find(list.current[i]?.target)?.getBoundingClientRect() ?? null);
    if (card.current) setSize({ w: card.current.offsetWidth, h: card.current.offsetHeight });
  }, [i]);

  useEffect(() => { if (open) setI(0); }, [open]);

  useLayoutEffect(() => {
    if (!open) return;
    list.current[i]?.before?.();
    // Tab badalne ke baad naya hissa ban jaye, phir us tak le jayein.
    const t = setTimeout(() => {
      find(list.current[i]?.target)?.scrollIntoView({ block: "nearest", inline: "nearest" });
      place();
      card.current?.focus();
    }, 60);
    const settle = setInterval(place, 250);
    window.addEventListener("resize", place);
    window.addEventListener("scroll", place, true);
    return () => { clearTimeout(t); clearInterval(settle); window.removeEventListener("resize", place); window.removeEventListener("scroll", place, true); };
  }, [open, i, place]);

  const last = i === steps.length - 1;
  const next = useCallback(() => (last ? onClose() : setI((n) => n + 1)), [last, onClose]);
  const back = useCallback(() => setI((n) => Math.max(0, n - 1)), []);

  useEffect(() => {
    if (!open) return;
    const key = (e: KeyboardEvent) => {
      if (e.key === "Escape") onClose();
      if (e.key === "ArrowRight") next();
      if (e.key === "ArrowLeft") back();
    };
    window.addEventListener("keydown", key);
    return () => window.removeEventListener("keydown", key);
  }, [open, next, back, onClose]);

  if (!open || !step) return null;

  const pad = 6, gap = 14, vw = innerWidth, vh = innerHeight;
  let left = (vw - size.w) / 2, top = (vh - size.h) / 2;
  if (box) {
    left = box.left + box.width / 2 - size.w / 2;
    if (vh - box.bottom > size.h + gap + pad) top = box.bottom + gap;
    else if (box.top > size.h + gap + pad) top = box.top - size.h - gap;
    else {
      top = box.top + 16;
      if (box.right + gap + size.w < vw) left = box.right + gap;
      else if (box.left - gap - size.w > 0) left = box.left - gap - size.w;
      else top = vh - size.h - 16;
    }
  }
  left = Math.max(12, Math.min(left, vw - size.w - 12));
  top = Math.max(12, Math.min(top, vh - size.h - 12));

  return (
    <div className="tour">
      <div className={box ? "tour-hole" : "tour-dim"} style={box ? { left: box.left - pad, top: box.top - pad, width: box.width + pad * 2, height: box.height + pad * 2 } : undefined} />
      <div ref={card} className="tour-card" role="dialog" aria-modal="true" aria-labelledby="tour-t" aria-describedby="tour-b" tabIndex={-1} style={{ left, top }}>
        <button className="icon tour-x" onClick={onClose} aria-label="Guide band karein"><X size={16} /></button>
        <h3 id="tour-t">{step.title}</h3>
        <p id="tour-b">{step.body}</p>
        <div className="tour-f">
          <span className="fine">{i + 1} / {steps.length}</span>
          {i > 0 && <button className="btn sm" onClick={back}>Wapas</button>}
          <button className="btn primary sm" onClick={next}>{last ? "Samajh gaya" : "Aage"}</button>
        </div>
      </div>
    </div>
  );
}

/** Pehli dafa khud khulta hai, baad mein sirf Guide button se. */
export function useTour(name: string, ready: boolean) {
  const [open, setOpen] = useState(false);
  useEffect(() => {
    if (!ready) return;
    try { if (localStorage.getItem(`tour:${name}`)) return; } catch { return; }
    const t = setTimeout(() => setOpen(true), 700);
    return () => clearTimeout(t);
  }, [name, ready]);
  const close = useCallback(() => {
    setOpen(false);
    try { localStorage.setItem(`tour:${name}`, "1"); } catch { /* private mode */ }
  }, [name]);
  return { open, start: () => setOpen(true), close };
}
