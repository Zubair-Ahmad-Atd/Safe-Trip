export type Report = {
  khulasa: string;
  kya_hua: string;
  suna_gaya: string[];
  kitne_log: string;
  hulya: string;
  gaari: string;
  hathyar: string;
  yaqeen: string;
};
export type Facts = { naam: string; wajah: string; waqt: string; manzil: string; shuru: string; aakhri: string; photos: number; audio: number };
export type ReportResult = { report: Report | null; facts: Facts; model?: string; note?: string };

export const FIELDS: [keyof Report, string][] = [
  ["kya_hua", "Kya hua"], ["suna_gaya", "Jo suna gaya"], ["kitne_log", "Kitne log"], ["hulya", "Hulya"],
  ["gaari", "Gaari ya bike"], ["hathyar", "Hathyar"], ["yaqeen", "Kitna yaqeen"],
];

export function asText({ report, facts }: ReportResult) {
  const l = [
    "NIGEHBAN REPORT", "",
    `Naam: ${facts.naam}`, `Alert: ${facts.wajah}`, `Waqt: ${facts.waqt}`, `Manzil: ${facts.manzil}`,
    `Shuru ki jagah: ${facts.shuru}`, `Aakhri jagah: ${facts.aakhri}`, `Saboot: ${facts.photos} photo, ${facts.audio} audio`,
  ];
  if (report) {
    l.push("", `Khulasa: ${report.khulasa}`);
    for (const [k, t] of FIELDS) {
      const v = report[k];
      l.push(`${t}: ${Array.isArray(v) ? (v.length ? v.map((x) => `"${x}"`).join(", ") : "Kuch saaf nahi suna gaya") : v}`);
    }
    l.push("", "AI ne tayyar ki. Asli photos aur audio saath dekhein. Ye kisi ki pehchan nahi karti.");
  }
  return l.join("\n");
}
