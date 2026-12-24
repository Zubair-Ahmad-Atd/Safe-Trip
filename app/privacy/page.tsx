import type { Metadata } from "next";
import Logo from "@/components/Logo";

export const metadata: Metadata = { title: "Privacy Policy · Nigehban" };

export default function Privacy() {
  return (
    <main className="doc">
      <a className="logo dark" href="/"><Logo size={28} /> <b>Nigehban</b></a>
      <h1>Privacy Policy</h1>
      <p className="muted">Aakhri tabdeeli: 25 December 2026</p>

      <h2>Hum kya jama karte hain</h2>
      <ul>
        <li>Account: naam, email aur password (password hum parh nahi sakte).</li>
        <li>Nigehban: jin logon ko aap add karte hain un ka naam aur (agar dein) email.</li>
        <li>Safar ke dauran: location, battery aur waqt.</li>
        <li>Sirf alert par, ya agar aap &quot;Shuru se recording&quot; on karein: camera ki photo aur mic ki awaaz.</li>
        <li>PIN sirf hash ki shakal mein, asal PIN kisi ke paas nahi.</li>
      </ul>

      <h2>Kaun dekh sakta hai</h2>
      <ul>
        <li>Aap khud, aur sirf wo nigehban jinhon ne aap ka code dal kar judna qabool kiya.</li>
        <li>&quot;Shuru se recording&quot; ki photo aur awaaz nigehbanon ko sirf alert ke baad dikhti hai. Safar khairiyat se khatam ho to ye khud mit jati hai.</li>
        <li>Alert ka saboot mitaya nahi ja sakta, taake chor bhi use khatam na kar sake.</li>
        <li>Hum aap ka data bechte nahi aur ishtehar ke liye istemal nahi karte.</li>
      </ul>

      <h2>Kahan rakha jata hai</h2>
      <p>Data Supabase (cloud database aur storage) par rakha jata hai. AI report banate waqt alert ki photo aur awaaz Google Gemini ko bheji jati hai, sirf report ke liye. Report mein kisi ki shanakht nahi ki jati.</p>
      <p>Email alert Brevo ke zariye bheje jate hain.</p>

      <h2>Aap ka ikhtiyar</h2>
      <ul>
        <li>App mein Settings &gt; Account delete karein: account aur sab data hamesha ke liye mit jata hai.</li>
        <li>Kisi bhi nigehban ko jab chahein hata sakte hain, aur nigehban bhi khud hat sakta hai.</li>
      </ul>

      <h2>Zaroori baat</h2>
      <p>Nigehban police ya emergency service nahi. Foran khatre mein 15 par call karein.</p>

      <p><a href="/">Wapas</a></p>
    </main>
  );
}
