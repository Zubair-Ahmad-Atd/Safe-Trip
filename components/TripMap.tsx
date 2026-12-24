"use client";

import { useEffect, useRef } from "react";
import L from "leaflet";
import type { Point } from "@/lib/cloud";

const KARACHI: L.LatLngTuple = [24.9207, 67.0312];

export default function TripMap({ points, alarm }: { points: Point[]; alarm: boolean }) {
  const box = useRef<HTMLDivElement>(null);
  const map = useRef<L.Map | null>(null);
  const layer = useRef<L.LayerGroup | null>(null);
  const placed = useRef(false);

  useEffect(() => {
    const m = L.map(box.current!).setView(KARACHI, 11);
    L.tileLayer("https://tile.openstreetmap.org/{z}/{x}/{y}.png", {
      maxZoom: 19,
      attribution: '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>',
    }).addTo(m);
    layer.current = L.layerGroup().addTo(m);
    map.current = m;
    // Panel ka size badle (phone ghumana, tab) to naqsha poora bhara rahe.
    const size = new ResizeObserver(() => m.invalidateSize());
    size.observe(box.current!);
    placed.current = false;
    return () => { size.disconnect(); m.remove(); map.current = null; };
  }, []);

  useEffect(() => {
    const last = points.at(-1);
    if (!map.current || !layer.current || !last) return;
    const color = alarm ? "#d93036" : "#171717";
    layer.current.clearLayers();
    L.polyline(points.map((p) => [p.lat, p.lng] as L.LatLngTuple), { color, weight: 4 }).addTo(layer.current);
    if (last.accuracy) L.circle([last.lat, last.lng], { radius: last.accuracy, color, weight: 1, fillOpacity: 0.1 }).addTo(layer.current);
    L.circleMarker([last.lat, last.lng], { radius: 9, color: "#fff", weight: 3, fillColor: color, fillOpacity: 1 }).addTo(layer.current);
    if (placed.current) map.current.panTo([last.lat, last.lng]);
    else map.current.setView([last.lat, last.lng], 16);
    placed.current = true;
  }, [points, alarm]);

  return <div ref={box} className="map" aria-label="Safar ka naqsha" />;
}
