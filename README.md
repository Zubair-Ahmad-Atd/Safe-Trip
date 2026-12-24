# Nigehban

Safar mein aap ke apno ki nazar. Android app (Flutter) + ghar walon ki website (Next.js) + Supabase.

## Hisse
- `supabase/setup.sql`: poora database, security (RLS), email alert, cloud watchdog. SQL Editor mein ek dafa chalayein (dobara chalana bhi mehfooz hai).
- `app/`: Android app. `flutter build apk --release`
- `website/`: ghar walon ka dashboard aur AI report. Vercel par deploy karein.

## Website ke env (Vercel > Settings > Environment Variables)
- `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_KEY` (publishable key)
- `GEMINI_API_KEY` (sirf server par, kabhi `NEXT_PUBLIC_` na lagayein)
- optional `GEMINI_MODEL`

## Email alert (Brevo)
SQL Editor mein:
```sql
insert into app_config(key,value) values
 ('brevo_key','xkeysib-...'),('sender_email','aap@domain.com'),('site_url','https://aap-ki-site.vercel.app')
on conflict (key) do update set value = excluded.value;
```

## Release signing
`app/android/key.properties` aur `.jks` file GitHub par kabhi na dalein (`.gitignore` mein hain). Key kho gayi to app update nahi ho sakegi.

## Kaise kaam karta hai
1. User safar shuru karta hai (minute aur manzil). App har 10 second location aur battery bhejti hai.
2. Alert: kaali screen par 3 tez tap, SOS button, dabao wala (duress) PIN, 5 ghalat PIN, power menu khulna, timer khatam, ya 90 second phone khamosh.
3. Alert par back/front camera photo aur 10 second audio cloud par jate hain, ghar walon ko app notification, website par siren, aur email.
4. Ghar wala 8 harfi code se judta hai. Sirf email likhne se kisi ko access nahi milta.
