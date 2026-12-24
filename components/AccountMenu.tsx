"use client";

import { useState } from "react";
import { cloud, explain } from "@/lib/cloud";

/** Header ka menu: logout aur account delete. */
export default function AccountMenu({ name }: { name: string }) {
  const [busy, setBusy] = useState(false);

  async function remove() {
    const yes = confirm(
      "Account hamesha ke liye delete karein?\n\nAap ka account, sab safar, location, photo, awaaz aur nigehbanon ki list mit jayegi. Ye wapas nahi ho sakta.",
    );
    if (!yes) return;
    setBusy(true);
    try {
      const { data: files, error } = await cloud().rpc("begin_delete_account");
      if (error) throw error;
      const list = (files ?? []) as string[];
      for (let i = 0; i < list.length; i += 100) {
        const { error: e } = await cloud().storage.from("evidence").remove(list.slice(i, i + 100));
        if (e) throw e;
      }
      const { error: e2 } = await cloud().rpc("delete_my_account");
      if (e2) throw e2;
      await cloud().auth.signOut();
    } catch (e) {
      alert(explain(e instanceof Error ? e.message : String(e)));
      setBusy(false);
    }
  }

  return (
    <details className="menu">
      <summary className="face" aria-label="Account">{name.slice(0, 1).toUpperCase() || "?"}</summary>
      <div className="menu-list">
        <p className="fine">{name}</p>
        <a href="/download">App install karein</a>
        <a href="/privacy">Privacy Policy</a>
        <button onClick={() => cloud().auth.signOut()}>Logout</button>
        <button className="bad" disabled={busy} onClick={remove}>{busy ? "Delete ho raha hai..." : "Account delete karein"}</button>
      </div>
    </details>
  );
}
