// Vercel build se pehle database khud update karta hai (agar DATABASE_URL diya ho).
// setup.sql dobara chalana mehfooz hai, is liye har deploy par chal sakta hai.
// DATABASE_URL na ho to kuch nahi karta: tab setup.sql Supabase SQL Editor mein khud chalayein.
import { readFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import pg from "pg";

const url = process.env.DATABASE_URL || process.env.POSTGRES_URL_NON_POOLING;
if (!url) {
  console.log("[db] DATABASE_URL nahi diya, database update chhor diya.");
  process.exit(0);
}

const here = dirname(fileURLToPath(import.meta.url));
const file = [join(here, "../../supabase/setup.sql"), join(here, "../db/setup.sql")].find(existsSync);
if (!file) {
  console.error("[db] setup.sql nahi mili (supabase/setup.sql ya website/db/setup.sql).");
  process.exit(1);
}

const client = new pg.Client({ connectionString: url, ssl: url.includes("localhost") || url.includes("127.0.0.1") ? false : { rejectUnauthorized: false } });
try {
  await client.connect();
  await client.query("begin");
  // Do deploy ek saath chalein to bhi ek waqt mein ek hi update.
  await client.query("select pg_advisory_xact_lock(424242)");
  await client.query(readFileSync(file, "utf8"));
  await client.query("commit");
  console.log(`[db] ${file.includes("supabase") ? "supabase/setup.sql" : "db/setup.sql"} chal gayi. Database tayyar.`);
} catch (e) {
  await client.query("rollback").catch(() => {});
  console.error("[db] Database update nahi hua:", e.message);
  process.exit(1);
} finally {
  await client.end().catch(() => {});
}
