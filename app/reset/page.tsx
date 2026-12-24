"use client";

import { useEffect, useRef, useState } from "react";
import Logo from "@/components/Logo";
import { cloud, configured, explain } from "@/lib/cloud";

export default function Reset() {
  const [ready, setReady] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);
  const ok = useRef(false);

  useEffect(() => {
    if (!configured) return;
    // Email ka link khulte hi Supabase ek waqti session bana deta hai.
    const { data } = cloud().auth.onAuthStateChange((event, s) => {
      if (s && (event === "PASSWORD_RECOVERY" || event === "INITIAL_SESSION" || event === "SIGNED_IN")) {
        ok.current = true;
        setReady(true);
      }
    });
    const t = setTimeout(() => {
      if (!ok.current) setError("Link purana ho gaya ya ghalat hai. Login page se dobara link mangwayein.");
    }, 6000);
    return () => { data.subscription.unsubscribe(); clearTimeout(t); };
  }, []);

  async function submit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    const a = String(form.get("a")), b = String(form.get("b"));
    if (a !== b) return setError("Dono password ek jaise nahi.");
    setBusy(true);
    setError(null);
    const { error } = await cloud().auth.updateUser({ password: a });
    setBusy(false);
    if (error) setError(explain(error.message));
    else setDone(true);
  }

  return (
    <main className="auth">
      <div className="auth-b"><Logo size={44} /><h1>Naya password</h1></div>
      <div className="card authcard">
        {done ? (
          <>
            <p className="note">Password badal gaya. Ab app ya website mein naye password se login karein.</p>
            <a className="btn primary" href="/">Website kholein</a>
          </>
        ) : ready ? (
          <form onSubmit={submit} className="stack">
            <label>Naya password<input name="a" type="password" minLength={8} autoComplete="new-password" required /></label>
            <label>Dobara likhein<input name="b" type="password" minLength={8} autoComplete="new-password" required /></label>
            {error && <p className="alertbox" role="alert">{error}</p>}
            <button className="btn primary" disabled={busy}>{busy ? "Ruk jaiye..." : "Password badlein"}</button>
          </form>
        ) : error ? (
          <><p className="alertbox">{error}</p><a className="btn primary" href="/">Wapas</a></>
        ) : (
          <p className="muted">Link check ho raha hai...</p>
        )}
      </div>
    </main>
  );
}
