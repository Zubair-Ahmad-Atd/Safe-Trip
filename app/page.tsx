"use client";

import { useEffect, useState } from "react";
import type { Session } from "@supabase/supabase-js";
import { cloud, configured } from "@/lib/cloud";
import Dashboard from "@/components/Dashboard";
import Landing from "@/components/Landing";

export default function Page() {
  const [session, setSession] = useState<Session | null>();

  useEffect(() => {
    if (!configured) return;
    const { data } = cloud().auth.onAuthStateChange((_event, s) => setSession(s));
    return () => data.subscription.unsubscribe();
  }, []);

  if (!configured) {
    return (
      <main className="auth">
        <div className="card">
          <h1>Website adhoori set hai</h1>
          <p className="muted">Vercel mein NEXT_PUBLIC_SUPABASE_URL aur NEXT_PUBLIC_SUPABASE_KEY dal kar dobara deploy karein.</p>
        </div>
      </main>
    );
  }
  if (session === undefined) return <div className="splash" aria-busy="true" />;
  if (!session) return <Landing />;
  return <Dashboard key={session.user.id} session={session} />;
}
