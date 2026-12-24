"use client";

import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { Bell, Camera, Check, Copy, Download, MapPin, Mic, Smartphone } from "lucide-react";
import Logo from "@/components/Logo";
import { APK_URL } from "@/lib/cloud";

const STEPS = [
  ["Download karein", "Upar wala button dabayein. Chrome kahe ke \"file nuqsan de sakti hai\" to \"Download anyway\" chunein. Ye har us app par aata hai jo Play Store se bahar ki ho."],
  ["File kholein", "Download poora hote hi notification dabayein, ya Files > Downloads mein nigehban.apk kholein."],
  ["Ek dafa ijazat dein", "Phone \"unknown apps\" ki ijazat maange to Settings > \"Allow from this source\" on kar ke wapas aayein."],
  ["Install dabayein", "Play Protect pooche to \"More details\" > \"Install anyway\". Phir Open dabayein, app khud aage ka raasta dikhayegi."],
];

const PERMS = [
  [MapPin, "Location", "Raste bhar ghar walon ko aap ki jagah dikhti hai. Is ke baghair safar shuru nahi hota."],
  [Camera, "Camera", "Sirf alert par photo leta hai, ya jab aap khud recording on karein."],
  [Mic, "Mic", "Sirf alert par 10 second ke tukron mein awaaz mehfooz karta hai."],
  [Bell, "Notification", "Jin ka aap khayal rakhte hain, un ke khatre ki khabar."],
] as const;

export default function Install() {
  const [qr, setQr] = useState("");
  const [link, setLink] = useState("");
  const [device, setDevice] = useState<"android" | "ios" | "pc">("android");
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    const url = `${location.origin}/download`;
    setLink(url);
    setDevice(/android/i.test(navigator.userAgent) ? "android" : /iphone|ipad/i.test(navigator.userAgent) ? "ios" : "pc");
    QRCode.toDataURL(url, { margin: 0, width: 320, color: { dark: "#171717", light: "#ffffff" } }).then(setQr).catch(() => {});
  }, []);

  return (
    <div className="site">
      <header className="nav">
        <a className="brand" href="/"><Logo size={24} /> Nigehban</a>
        <nav><a href="/demo">Demo</a><a className="btn" href="/#login">Login</a></nav>
      </header>
      <main className="install">
        <section className="install-top">
          <div>
            <h1>Nigehban ko apne phone par lagayein</h1>
            <p className="lead">Muft Android app. Install karne mein taqreeban ek minute lagta hai.</p>
            {device === "ios" && <p className="alertbox">Ye app sirf Android par chalti hai. iPhone par aap ghar wale ban kar <a href="/#login">website</a> se nazar rakh sakte hain.</p>}
            <div className="row wrap">
              <a className="btn primary lg" href={APK_URL} download><Download size={18} /> APK download karein</a>
              <button className="btn lg" onClick={() => navigator.clipboard.writeText(link).then(() => { setCopied(true); setTimeout(() => setCopied(false), 2000); })}>
                {copied ? <Check size={18} /> : <Copy size={18} />} {copied ? "Link copy ho gaya" : "Link copy karein"}
              </button>
            </div>
            <p className="fine">Android 7 ya naya. Bohat purana phone ho aur install na ho to <a href="/nigehban-arm32.apk" download>ye version</a> lein. Purani app ki wajah se install ruke to pehle wo hata dein.</p>
          </div>
          {device === "pc" && (
            <div className="qr">
              {/* eslint-disable-next-line @next/next/no-img-element */}
              {qr && <img src={qr} width={160} height={160} alt="Install page ka QR code" />}
              <p><Smartphone size={16} /> Phone ke camera se scan karein</p>
            </div>
          )}
        </section>

        <section>
          <h2>Install kaise hogi</h2>
          <ol className="ladder">
            {STEPS.map(([t, d], i) => <li key={t}><span className="n">{i + 1}</span><div><h3>{t}</h3><p>{d}</p></div></li>)}
          </ol>
        </section>

        <section>
          <h2>App kya ijazat maangegi, aur kyun</h2>
          <ul className="plain rows">
            {PERMS.map(([I, t, d]) => <li key={t}><I size={18} /><b>{t}</b><span>{d}</span></li>)}
          </ul>
        </section>

        <section className="next">
          <h2>Install ke baad</h2>
          <p>App khulte hi account banayein, ek ghar wale ko jorein aur PIN rakhein. Ghar wala apna code <a href="/">isi website</a> par ya app mein dalta hai.</p>
          <a className="btn" href="/demo">Pehle demo dekhna hai</a>
        </section>
      </main>
    </div>
  );
}
