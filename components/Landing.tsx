import { ArrowRight, Download, Eye, FileText, Hand, KeyRound, MapPin, Mic, PhoneOff, Smartphone } from "lucide-react";
import AuthCard from "@/components/AuthCard";
import Logo from "@/components/Logo";

const FEATURES = [
  [Hand, "3 tez tap, khamosh alert", "Kaali screen par teen tap. Samne wale ko pata nahi chalta, ghar walon ko foran khabar."],
  [KeyRound, "Dabao wala PIN", "Koi zabardasti PIN mangwaye to doosra PIN dalein. Screen par safar khatam, asal mein alert."],
  [PhoneOff, "Phone band ho to bhi", "90 second raabta tootne, waqt guzarne ya 5 ghalat PIN par alert khud lagta hai."],
  [Mic, "Saboot cloud par", "Photo aur awaaz foran upload hoti hain. Phone chhin jaye tab bhi saboot mehfooz."],
  [MapPin, "Live location", "Har 10 second mein nayi jagah aur battery, naqshe par."],
  [FileText, "AI report", "Saboot se saaf report, jo police ko di ja sake."],
] as const;

export default function Landing() {
  return (
    <div className="site">
      <header className="nav">
        <a className="brand" href="/"><Logo size={24} /> Nigehban</a>
        <nav>
          <a className="hide-s" href="#kaise">Kaise chalta hai</a>
          <a href="/demo">Demo</a>
          <a className="btn" href="#login">Login</a>
        </nav>
      </header>

      <section className="hero">
        <div>
          <h1>Safar mein aap ke apno ki nazar</h1>
          <p className="lead">Khatre mein ek khamosh ishara, aur ghar walon tak live location, photo aur awaaz foran pohanch jati hai.</p>
          <div className="row wrap">
            <a className="btn primary lg" href="/download"><Download size={18} /> Android app</a>
            <a className="btn lg" href="/demo">Demo dekhein <ArrowRight size={16} /></a>
          </div>
        </div>
        <AuthCard />
      </section>

      <section className="block" id="kaise">
        <h2>Do log, ek code</h2>
        <div className="duo">
          <section>
            <h3><Smartphone size={18} /> Safar karne wala</h3>
            <ol>
              <li>App mein ghar wale ko add karein. 8 harf ka code milta hai.</li>
              <li>Wo code WhatsApp par bhej dein.</li>
              <li>Nikalte waqt manzil aur waqt chunein, safar shuru.</li>
              <li>Pohanch kar PIN dalein. Safar khatam.</li>
            </ol>
            <a className="btn" href="/download">App install karein</a>
          </section>
          <section>
            <h3><Eye size={18} /> Ghar wala</h3>
            <ol>
              <li>Yahan ya app mein account banayein.</li>
              <li>Mila hua code dalein.</li>
              <li>Safar shuru hote hi live location dekhein.</li>
              <li>Alert par siren, notification aur email.</li>
            </ol>
            <a className="btn" href="#login">Account banayein</a>
          </section>
        </div>
      </section>

      <section className="block">
        <h2>Khatre mein kya hota hai</h2>
        <ul className="plain feats">
          {FEATURES.map(([I, t, d]) => <li key={t}><I size={18} /><h3>{t}</h3><p>{d}</p></li>)}
        </ul>
      </section>

      <footer className="foot">
        <p><b>Foran khatre mein 15 par call karein.</b> Nigehban police ki jagah nahi leta.</p>
        <p className="fine"><a href="/privacy">Privacy Policy</a> · © {new Date().getFullYear()} Nigehban</p>
      </footer>
    </div>
  );
}
