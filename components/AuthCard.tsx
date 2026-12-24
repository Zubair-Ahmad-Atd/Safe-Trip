"use client";

import { useState } from "react";
import { cloud, explain } from "@/lib/cloud";

type Mode = "signup" | "login" | "forgot";

export default function AuthCard() {
  const [mode, setMode] = useState<Mode>(() =>
    typeof location !== "undefined" && location.search.includes("code=") ? "signup" : "login",
  );
  const [busy, setBusy] = useState(false);
  const [show, setShow] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [note, setNote] = useState<string | null>(null);

  function go(m: Mode) {
    setMode(m);
    setError(null);
    setNote(null);
  }

  async function submit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    const email = String(form.get("email")).trim().toLowerCase();
    const password = String(form.get("password") ?? "");
    setBusy(true);
    setError(null);
    setNote(null);
    // Code wala link signup ke baad bhi wahi rahe, taake tasdeeq ke baad khud jud jaye.
    const back = location.origin + location.pathname + location.search;
    if (mode === "signup") {
      const { data, error } = await cloud().auth.signUp({
        email, password, options: { data: { name: String(form.get("name")).trim() }, emailRedirectTo: back },
      });
      if (error) setError(explain(error.message));
      else if (!data.session) {
        go("login");
        setNote(`Account ban gaya. ${email} par tasdeeq ka link bheja hai. Link dabayein, phir login karein.`);
      }
    } else if (mode === "login") {
      const { error } = await cloud().auth.signInWithPassword({ email, password });
      if (error) setError(explain(error.message));
    } else {
      const { error } = await cloud().auth.resetPasswordForEmail(email, { redirectTo: location.origin + "/reset" });
      if (error) setError(explain(error.message));
      else {
        go("login");
        setNote("Agar is email se account hai to naya password banane ka link bhej diya gaya hai.");
      }
    }
    setBusy(false);
  }

  const title = mode === "signup" ? "Account banayein" : mode === "login" ? "Login karein" : "Password bhool gaye?";
  return (
    <form className="card authcard" onSubmit={submit} id="login">
      <h2>{title}</h2>
      {mode !== "forgot" && typeof location !== "undefined" && location.search.includes("code=") && <p className="alertbox amberbox">Aap ka code mehfooz hai. Account bante hi khud jur jayein ge.</p>}
      {mode === "forgot" && <p className="muted small">Apni email likhein, hum naya password banane ka link bhejenge.</p>}
      {mode === "signup" && <label>Aap ka naam<input name="name" required maxLength={60} autoComplete="name" /></label>}
      <label>Email<input name="email" type="email" autoComplete="email" required /></label>
      {mode !== "forgot" && (
        <label>
          Password
          <span className="pw">
            <input name="password" type={show ? "text" : "password"} minLength={mode === "signup" ? 8 : 1}
              autoComplete={mode === "signup" ? "new-password" : "current-password"} required />
            <button type="button" className="pw-toggle" onClick={() => setShow(!show)} aria-label={show ? "Password chhupayein" : "Password dikhayein"}>
              {show ? "Chhupayein" : "Dikhayein"}
            </button>
          </span>
        </label>
      )}
      {mode === "login" && <button type="button" className="link right" onClick={() => go("forgot")}>Password bhool gaye?</button>}
      {error && <p className="alertbox" role="alert">{error}</p>}
      {note && <p className="note" role="status">{note}</p>}
      <button className="btn primary lg" disabled={busy}>
        {busy ? "Ruk jaiye..." : mode === "signup" ? "Account banayein" : mode === "login" ? "Login" : "Link bhejein"}
      </button>
      <p className="switch">
        {mode === "signup" ? "Pehle se account hai? " : "Naye hain? "}
        <button type="button" className="link" onClick={() => go(mode === "signup" ? "login" : "signup")}>
          {mode === "signup" ? "Login karein" : "Account banayein"}
        </button>
      </p>
      {mode === "signup" && <p className="muted tiny">Account bana kar aap hamari <a href="/privacy">Privacy Policy</a> maan rahe hain.</p>}
    </form>
  );
}
