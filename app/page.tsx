"use client";

import { useEffect, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { clearConfig, cloud, readConfig, saveConfig } from "@/lib/cloud";
import Dashboard from "@/components/Dashboard";

export default function Page() {
  // undefined = abhi browser se parha nahi
  const [ready, setReady] = useState<boolean>();
  const [session, setSession] = useState<Session | null>();

  useEffect(() => setReady(!!readConfig()), []);

  useEffect(() => {
    if (!ready) return;
    const { data } = cloud().auth.onAuthStateChange((_event, s) => setSession(s));
    return () => data.subscription.unsubscribe();
  }, [ready]);

  if (ready === undefined) return null;
  if (!ready) return <Setup onDone={() => setReady(true)} />;
  if (session === undefined) return null;
  if (!session) return <Login />;
  return <Dashboard key={session.user.id} session={session} />;
}

function Setup({ onDone }: { onDone: () => void }) {
  const [url, setUrl] = useState("");
  const [key, setKey] = useState("");
  const [error, setError] = useState<string | null>(null);
  return (
    <main className="card">
      <h1>Cloud se jorein</h1>
      <p className="muted">Supabase mein Connect dabayein aur wahan se ye do cheezein yahan paste karein.</p>
      <form
        onSubmit={(e) => {
          e.preventDefault();
          const problem = saveConfig(url, key);
          setError(problem);
          if (!problem) onDone();
        }}
      >
        <label>Project URL<input value={url} onChange={(e) => setUrl(e.target.value)} placeholder="https://abcd.supabase.co" required /></label>
        <label>Publishable key<input value={key} onChange={(e) => setKey(e.target.value)} placeholder="sb_publishable_..." required /></label>
        {error && <p className="error" role="alert">{error}</p>}
        <button className="primary">Jorein</button>
      </form>
    </main>
  );
}

function Login() {
  const [isNew, setIsNew] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function submit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    const email = String(form.get("email")).trim();
    const password = String(form.get("password"));
    setBusy(true);
    setError(null);
    const { data, error } = isNew
      ? await cloud().auth.signUp({ email, password, options: { data: { name: String(form.get("name")).trim() } } })
      : await cloud().auth.signInWithPassword({ email, password });
    setBusy(false);
    if (error) setError(error.message);
    else if (!data.session) setError("Account ban gaya, lekin Supabase email ki tasdeeq maang raha hai. Confirm email band karein.");
  }

  return (
    <main className="card">
      <h1>Safe Trip</h1>
      <p className="muted">Phone chhin jaye, saboot nahi. Apnay safar ya ghar walon ka safar yahan dekhein.</p>
      <form onSubmit={submit}>
        {isNew && <label>Naam<input name="name" required /></label>}
        <label>Email<input name="email" type="email" autoComplete="email" required /></label>
        <label>Password<input name="password" type="password" minLength={6} autoComplete={isNew ? "new-password" : "current-password"} required /></label>
        {error && <p className="error" role="alert">{error}</p>}
        <button className="primary" disabled={busy}>{isNew ? "Account banayein" : "Login"}</button>
      </form>
      <button className="link" onClick={() => { setIsNew(!isNew); setError(null); }}>
        {isNew ? "Pehle se account hai? Login karein" : "Naya account banayein"}
      </button>
      {!process.env.NEXT_PUBLIC_SUPABASE_URL && (
        <button className="link" onClick={() => { clearConfig(); location.reload(); }}>Cloud badlein</button>
      )}
    </main>
  );
}
