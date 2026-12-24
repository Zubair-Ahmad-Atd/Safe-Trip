import type { Metadata } from "next";
import Logo from "@/components/Logo";
import { APK_URL } from "@/lib/cloud";

export const metadata: Metadata = { title: "App download · Nigehban" };

export default function Download() {
  return (
    <main className="doc">
      <a className="logo dark" href="/"><Logo size={28} /> <b>Nigehban</b></a>
      <h1>Android app download karein</h1>
      <p className="muted">Android 7 ya naya phone. Play Store par abhi nahi hai, is liye seedha yahan se install hoti hai.</p>
      <p><a className="amber big" href={APK_URL} download>Nigehban APK download karein</a></p>

      <p className="muted small">Bohat purana phone ho aur install na ho to <a href="/nigehban-arm32.apk" download>ye version</a> lein.</p>

      <h2>Install kaise karein (1 minute)</h2>
      <ol className="steps-list">
        <li><b>Download dabayein.</b> Chrome pooche &quot;file harmful ho sakti hai&quot; to <b>Download anyway</b> dabayein.</li>
        <li><b>File kholein.</b> Notification ya Downloads mein <code>nigehban.apk</code> par tap karein.</li>
        <li><b>Ijazat dein.</b> Phone kahe &quot;is source se install ki ijazat nahi&quot; to <b>Settings</b> &gt; <b>Allow from this source</b> on karein, phir wapas aa kar <b>Install</b>.</li>
        <li><b>Play Protect</b> pooche to <b>Install anyway</b> dabayein (app Play Store par nahi, is liye ye sawal aata hai).</li>
        <li><b>App kholein</b> aur account banayein. Safar shuru karte waqt app Location, Camera aur Mic ki ijazat maangegi: teeno <b>Allow</b> karein, aur Notifications bhi.</li>
      </ol>

      <h2>Pehle se purani app hai?</h2>
      <p>Purani &quot;Safe Trip&quot; ya Nigehban app pehle uninstall karein, phir naya install karein.</p>

      <h2>Sirf ghar wale hain?</h2>
      <p>App zaroori nahi. <a href="/">Website par</a> account bana kar wo code dalein jo aap ko bheja gaya hai.</p>
    </main>
  );
}
