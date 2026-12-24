import AuthCard from "@/components/AuthCard";
import Logo from "@/components/Logo";
import { APK_URL } from "@/lib/cloud";

const STEPS = [
  ["1", "Ghar walon ko jorein", "App mein Ammi, Abbu ya bhai ko add karein. Unhein ek code jata hai; code dalte hi wo aap ke nigehban ban jate hain."],
  ["2", "Safar shuru karein", "Nikalte waqt manzil aur waqt dalein. Raste bhar aap ki location aur battery nigehbanon tak pohanchti rehti hai."],
  ["3", "PIN se khatam karein", "Pohanch kar apna PIN dalein. Waqt guzar jaye, phone band ho jaye ya raabta toot jaye, to alert khud chala jata hai."],
];

const FEATURES = [
  ["Khamosh alert", "Kaali screen par 3 tez tap. Kisi ko pata nahi chalta, nigehbanon ko foran khabar."],
  ["Dabao wala PIN", "Koi zabardasti PIN mangwaye to doosra PIN dalein: safar khatam dikhega, alert chala jayega."],
  ["Saboot cloud par", "Alert par photo, awaaz aur location foran upload. Phone chhin jaye tab bhi saboot mehfooz."],
  ["Phone band, phir bhi alert", "Phone band karne ki koshish ya 90 second raabta tootne par cloud khud alert karta hai."],
  ["Email aur notification", "Nigehbanon ko app notification, website par siren, aur email."],
  ["AI report", "Saboot ki saaf report jo police ya ghar walon ko di ja sake, print ya PDF."],
];

export default function Landing() {
  return (
    <div className="landing">
      <header className="l-top">
        <a className="logo" href="/"><Logo size={30} onDark /> <b>Nigehban</b></a>
        <nav>
          <a href="#kaise">Kaise kaam karta hai</a>
          <a className="ghost small" href="#login">Login</a>
        </nav>
      </header>

      <section className="hero">
        <div className="hero-text">
          <p className="eyebrow">Safar ki hifazat, Pakistan ke liye</p>
          <h1>Safar mein aap ke apno ki nazar</h1>
          <p className="lead">
            Nigehban aap ke safar par nazar rakhta hai. Khatre mein ek khamosh ishara, aur aap ke ghar walon tak live location,
            photo aur awaaz foran pohanch jati hai.
          </p>
          <div className="cta">
            {APK_URL && <a className="amber" href={APK_URL}>Android app download karein</a>}
            <a className="ghost" href="#kaise">Kaise kaam karta hai</a>
          </div>
          <p className="hint">Ghar wale hain aur code mila hai? Account bana kar code dalein, bas.</p>
        </div>
        <AuthCard />
      </section>

      <section className="steps" id="kaise">
        <h2>Teen qadam</h2>
        <ol>
          {STEPS.map(([n, t, d]) => (
            <li key={n}><span className="num">{n}</span><h3>{t}</h3><p className="muted">{d}</p></li>
          ))}
        </ol>
      </section>

      <section className="features">
        <h2>Kya kya milta hai</h2>
        <ul>
          {FEATURES.map(([t, d]) => (
            <li key={t}><h3>{t}</h3><p className="muted">{d}</p></li>
          ))}
        </ul>
      </section>

      <footer className="l-foot">
        <p><b>Foran khatre mein 15 par call karein.</b> Nigehban police ki jagah nahi leta.</p>
        <p className="muted small"><a href="/privacy">Privacy Policy</a> · © {new Date().getFullYear()} Nigehban</p>
      </footer>
    </div>
  );
}
