-- Nigehban: poora database.
-- Supabase > SQL Editor mein poora paste kar ke Run dabayein.
-- Purane Safe Trip database par bhi yehi chalayein: purane safar aur account mehfooz rehte hain.
-- Dobara chalane se masla nahi hota.

create extension if not exists pgcrypto with schema extensions;
create extension if not exists pg_cron;
create extension if not exists pg_net;

-- 1. TABLES -------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users on delete cascade,
  email text not null,
  name text not null default ''
);
alter table public.profiles add column if not exists deleting_at timestamptz;

-- PIN alag table mein hain jise app ya website seedha parh nahi sakti.
create table if not exists public.pins (
  user_id uuid primary key references auth.users on delete cascade,
  pin_hash text not null
);
alter table public.pins add column if not exists duress_hash text;

create table if not exists public.contacts (
  id bigint generated always as identity primary key,
  owner_id uuid not null default auth.uid() references auth.users on delete cascade,
  email text
);
alter table public.contacts alter column email drop not null;
alter table public.contacts drop constraint if exists contacts_email_check;
alter table public.contacts add constraint contacts_email_check
  check (email = lower(trim(email)) and email ~ '^[^@\s<>",;]+@[^@\s<>",;]+\.[^@\s<>",;]+$' and length(email) <= 200);
alter table public.contacts add column if not exists name text not null default '' check (length(name) <= 60);
alter table public.contacts add column if not exists code text;
alter table public.contacts add column if not exists contact_id uuid references auth.users on delete cascade;
alter table public.contacts add column if not exists contact_email text;
alter table public.contacts add column if not exists linked_at timestamptz;
-- Purane Safe Trip contacts ka naam nahi tha: email ka pehla hissa naam bana do.
update public.contacts set name = split_part(email, '@', 1) where coalesce(name, '') = '' and email is not null;

-- 8 harf ka code. 0/O aur 1/I/L nahi hain taake phone par parh kar bataya ja sake.
create or replace function public.new_code() returns text
language sql volatile set search_path = '' as $$
  select string_agg(substr('ABCDEFGHJKMNPQRSTUVWXYZ23456789', get_byte(b, i) % 31 + 1, 1), '')
  from (select extensions.gen_random_bytes(8) as b) r, generate_series(0, 7) i;
$$;
update public.contacts set code = public.new_code() where code is null;
alter table public.contacts alter column code set default public.new_code();
alter table public.contacts alter column code set not null;
create unique index if not exists contacts_owner_id_email_key on public.contacts (owner_id, email);
create unique index if not exists contacts_code on public.contacts (code);
create unique index if not exists contacts_link on public.contacts (owner_id, contact_id);
create index if not exists contacts_contact on public.contacts (contact_id);

create table if not exists public.trips (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users on delete cascade,
  user_name text not null default '',
  destination text not null default '',
  status text not null default 'active' check (status in ('active', 'emergency', 'ended')),
  reason text,
  wrong_pins int not null default 0,
  started_at timestamptz not null default now(),
  expires_at timestamptz not null,
  last_seen timestamptz not null default now(),
  emergency_at timestamptz,
  ended_at timestamptz
);
alter table public.trips drop constraint if exists trips_reason_check;
alter table public.trips add constraint trips_reason_check
  check (reason in ('secret', 'timer', 'signal_lost', 'stolen', 'wrong_pin', 'duress', 'sos', 'power_button', 'power_menu'));
alter table public.trips add column if not exists battery int check (battery between 0 and 100);
alter table public.trips add column if not exists pre_record boolean not null default false;
alter table public.trips add column if not exists last_wrong_pin timestamptz;
create unique index if not exists one_open_trip on public.trips (user_id) where status <> 'ended';
create index if not exists trips_user on public.trips (user_id, started_at desc);

create table if not exists public.locations (
  id bigint generated always as identity primary key,
  trip_id uuid not null references public.trips on delete cascade,
  lat double precision not null check (lat between -90 and 90),
  lng double precision not null check (lng between -180 and 180),
  accuracy double precision,
  created_at timestamptz not null default now()
);
create index if not exists locations_trip on public.locations (trip_id, id);

create table if not exists public.evidence (
  id bigint generated always as identity primary key,
  trip_id uuid not null references public.trips on delete cascade,
  kind text not null check (kind in ('photo', 'audio')),
  path text not null unique,
  created_at timestamptz not null default now()
);
create index if not exists evidence_trip on public.evidence (trip_id, id);

-- Email ki setting. Sirf aap (project ke malik) SQL Editor se dekh ya badal sakte hain.
create table if not exists public.app_config (
  key text primary key check (key in ('site_url', 'brevo_key', 'sender_email')),
  value text not null
);

-- 2. KAUN KYA DEKH SAKTA HAI ---------------------------------------------

-- Ghar wala wohi hai jis ne malik ka diya hua code apne account mein dala ho.
-- Sirf email milne par kuch nahi dikhta: warna koi bhi kisi ke email se account bana leta.
create or replace function public.can_view(owner uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select owner = auth.uid() or exists (
    select 1 from public.contacts c where c.owner_id = owner and c.contact_id = auth.uid()
  );
$$;

create or replace function public.can_view_trip(trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.trips t where t.id = trip and public.can_view(t.user_id));
$$;

-- "Pehle se recording" ghar walon ko tab tak nahi dikhti jab tak alert na lage.
create or replace function public.can_view_evidence(trip uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.trips t where t.id = trip
      and (t.user_id = auth.uid() or (t.emergency_at is not null and public.can_view(t.user_id)))
  );
$$;

-- File ka path: user/trip/naam
create or replace function public.can_add_file(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.trips t
    where t.user_id = auth.uid() and split_part(path, '/', 1) = t.user_id::text and split_part(path, '/', 2) = t.id::text
      and (t.status = 'emergency' or (t.status = 'active' and t.pre_record))
  );
$$;

-- Alert wala saboot koi nahi mita sakta, chor bhi nahi. Khairiyat wale safar ki recording malik mitata hai.
create or replace function public.can_delete_file(path text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.trips t
    where t.user_id = auth.uid() and split_part(path, '/', 1) = t.user_id::text and split_part(path, '/', 2) = t.id::text
      and (
        (t.status = 'ended' and t.emergency_at is null)
        -- Account delete karte waqt malik apni sab files mita sakta hai.
        or exists (select 1 from public.profiles p where p.id = auth.uid() and p.deleting_at is not null)
      )
  );
$$;

alter table public.profiles   enable row level security;
alter table public.pins       enable row level security;
alter table public.contacts   enable row level security;
alter table public.trips      enable row level security;
alter table public.locations  enable row level security;
alter table public.evidence   enable row level security;
alter table public.app_config enable row level security;

drop policy if exists "read profile" on public.profiles;
create policy "read profile" on public.profiles for select to authenticated using (public.can_view(id));

drop policy if exists "own contacts" on public.contacts;
create policy "own contacts" on public.contacts for all to authenticated
  using (owner_id = auth.uid()) with check (owner_id = auth.uid());

drop policy if exists "read trips" on public.trips;
create policy "read trips" on public.trips for select to authenticated using (public.can_view(user_id));

drop policy if exists "read locations" on public.locations;
create policy "read locations" on public.locations for select to authenticated using (public.can_view_trip(trip_id));

drop policy if exists "read evidence" on public.evidence;
create policy "read evidence" on public.evidence for select to authenticated using (public.can_view_evidence(trip_id));

-- Likhna sirf neeche wale functions ke zariye hota hai (contact add karne aur hatane ke siwa).
revoke all on public.profiles, public.pins, public.contacts, public.trips, public.locations, public.evidence, public.app_config
  from anon, authenticated;
grant select on public.profiles, public.trips, public.locations, public.evidence to authenticated;
grant select, delete on public.contacts to authenticated;
grant insert (name, email) on public.contacts to authenticated;

-- 3. EMAIL ------------------------------------------------------------------

create or replace function public.html(t text) returns text
language sql immutable set search_path = '' as $$
  select replace(replace(replace(replace(coalesce(t, ''), '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;');
$$;

-- Brevo se email. Setting na ho to chup chaap kuch nahi karta: alert website aur app par phir bhi jata hai.
create or replace function public.send_mail(to_email text, subject text, body text) returns bigint
language plpgsql security definer set search_path = '' as $$
declare api text; sender text;
begin
  select value into api from public.app_config where key = 'brevo_key';
  select value into sender from public.app_config where key = 'sender_email';
  if api is null or sender is null or to_email is null then return null; end if;
  return net.http_post(
    url := 'https://api.brevo.com/v3/smtp/email',
    headers := jsonb_build_object('api-key', api, 'Content-Type', 'application/json'),
    body := jsonb_build_object(
      'sender', jsonb_build_object('name', 'Nigehban', 'email', sender),
      'to', jsonb_build_array(jsonb_build_object('email', to_email)),
      'subject', subject,
      'htmlContent', '<div style="font:16px/1.6 Arial,sans-serif;color:#14213D;max-width:520px">' || body || '</div>')
  );
end $$;

create or replace function public.site_url() returns text
language sql stable security definer set search_path = '' as $$
  select rtrim(value, '/') from public.app_config where key = 'site_url';
$$;

create or replace function public.reason_text(reason text) returns text
language sql immutable set search_path = '' as $$
  select case reason
    when 'secret' then 'Khufia ishara diya gaya'
    when 'sos' then 'SOS dabaya gaya'
    when 'power_button' then 'Power button se SOS diya gaya'
    when 'power_menu' then 'Phone band karne ki koshish hui'
    when 'timer' then 'Pohanchne ka waqt guzar gaya, PIN nahi dala gaya'
    when 'signal_lost' then 'Phone ka raabta toot gaya'
    when 'stolen' then 'Phone chhin jane ki khabar di gayi'
    when 'wrong_pin' then 'Baar baar ghalat PIN dala gaya'
    when 'duress' then 'Dabao wala PIN dala gaya: koi majboor kar raha ho sakta hai'
  end;
$$;

-- Trip emergency bante hi har ghar wale ko email. Email fail ho to bhi alert nahi rukta.
create or replace function public.mail_alert() returns trigger
language plpgsql security definer set search_path = '' as $$
declare c record; spot text; site text := public.site_url();
begin
  if (select count(*) from public.trips t where t.user_id = new.user_id and t.emergency_at > now() - interval '1 hour') > 6 then
    return null; -- ek ghante mein had se zyada: spam roknay ke liye
  end if;
  select format('<p><a href="https://www.google.com/maps?q=%s,%s">Aakhri location naqshe par dekhein</a></p>', l.lat, l.lng)
    into spot from public.locations l where l.trip_id = new.id order by l.id desc limit 1;
  for c in select distinct coalesce(contact_email, email) as email from public.contacts
           where owner_id = new.user_id and coalesce(contact_email, email) is not null loop
    perform public.send_mail(c.email, 'EMERGENCY: ' || left(regexp_replace(new.user_name, '\s+', ' ', 'g'), 60),
      '<h2 style="color:#B42318">' || public.html(new.user_name) || ' khatre mein ho sakte hain</h2><p>'
      || public.html(public.reason_text(new.reason)) || '.</p>'
      || '<p>Waqt: ' || to_char(new.emergency_at at time zone 'Asia/Karachi', 'DD Mon, HH12:MI AM') || ' (Pakistan)</p>'
      || coalesce('<p>Ja rahe thay: ' || nullif(public.html(new.destination), '') || '</p>', '') || coalesce(spot, '')
      || coalesce('<p><a href="' || public.html(site) || '">Live location, photos aur audio dekhein</a></p>', '')
      || '<p>Pehle unhein call karein. Jawab na mile to police ko 15 par call karein.</p>');
  end loop;
  return null;
exception when others then
  raise warning 'alert email: %', sqlerrm;
  return null;
end $$;
drop trigger if exists mail_alert on public.trips;
drop trigger if exists mail_alert_insert on public.trips;
create trigger mail_alert after update of status on public.trips for each row
  when (new.status = 'emergency' and old.status = 'active') execute function public.mail_alert();
create trigger mail_alert_insert after insert on public.trips for each row
  when (new.status = 'emergency') execute function public.mail_alert();

-- Naya ghar wala: had 10. Email diya ho to code khud us ko chala jata hai.
create or replace function public.contact_limit() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if (select count(*) from public.contacts where owner_id = new.owner_id) >= 10 then
    raise exception 'Zyada se zyada 10 ghar wale add ho sakte hain';
  end if;
  return new;
end $$;
drop trigger if exists contact_limit on public.contacts;
create trigger contact_limit before insert on public.contacts for each row execute function public.contact_limit();

create or replace function public.mail_invite() returns trigger
language plpgsql security definer set search_path = '' as $$
declare who text; site text := public.site_url();
begin
  select name into who from public.profiles where id = new.owner_id;
  perform public.send_mail(new.email, left(regexp_replace(who, '\s+', ' ', 'g'), 60) || ' ne aap ko Nigehban par add kiya hai',
    '<h2>' || public.html(who) || ' chahte hain ke aap un ka khayal rakhein</h2>'
    || '<p>Khatre mein aap ko un ki live location, photos aur audio milenge.</p>'
    || '<p>Aap ka code:</p><p style="font-size:28px;font-weight:bold;letter-spacing:4px">' || new.code || '</p>'
    || coalesce('<p><a href="' || public.html(site) || '/?code=' || new.code || '">Yahan account bana kar code dalein</a></p>', ''));
  return null;
exception when others then
  raise warning 'invite email: %', sqlerrm;
  return null;
end $$;
drop trigger if exists mail_invite on public.contacts;
create trigger mail_invite after insert on public.contacts for each row
  when (new.email is not null) execute function public.mail_invite();

-- 4. FUNCTIONS ------------------------------------------------------------

-- Naya account bante hi profile ban jati hai.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, email, name)
  values (new.id, lower(new.email), left(coalesce(nullif(trim(new.raw_user_meta_data ->> 'name'), ''), split_part(new.email, '@', 1)), 60))
  on conflict (id) do nothing;
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.set_name(new_name text) returns void
language sql security definer set search_path = '' as $$
  update public.profiles set name = left(trim(new_name), 60) where id = auth.uid() and trim(new_name) <> '';
$$;

-- Ghar wala apne account mein code dalta hai. Jawab: malik ka naam.
create or replace function public.link_contact(invite text) returns text
language plpgsql security definer set search_path = '' as $$
declare c public.contacts; clean text := upper(regexp_replace(invite, '[^A-Za-z0-9]', '', 'g'));
begin
  if auth.uid() is null then raise exception 'login zaroori hai'; end if;
  select * into c from public.contacts where code = clean for update;
  if c.id is null then
    perform pg_sleep(0.5);
    raise exception 'Ye code nahi mila. App se dobara dekh kar likhein';
  end if;
  if c.owner_id = auth.uid() then raise exception 'Ye aap ka apna code hai. Isay ghar wale ke account mein dalein'; end if;
  if c.contact_id is not null and c.contact_id <> auth.uid() then raise exception 'Ye code istemal ho chuka hai. App mein naya ghar wala add karein'; end if;
  if exists (select 1 from public.contacts where owner_id = c.owner_id and contact_id = auth.uid() and id <> c.id) then
    delete from public.contacts where id = c.id; -- pehle se jure hue hain
  else
    update public.contacts set contact_id = auth.uid(), linked_at = now(),
      contact_email = (select p.email from public.profiles p where p.id = auth.uid())
    where id = c.id;
  end if;
  return (select p.name from public.profiles p where p.id = c.owner_id);
end $$;

-- Jin logon ka main khayal rakhta hoon, un ke taza safar ke saath.
create or replace function public.my_people() returns table (
  id uuid, name text, linked_at timestamptz, trip_id uuid, status text, reason text, destination text,
  started_at timestamptz, expires_at timestamptz, last_seen timestamptz, emergency_at timestamptz, ended_at timestamptz,
  battery int, lat double precision, lng double precision
)
language sql stable security definer set search_path = '' as $$
  select p.id, p.name, c.linked_at, t.id, t.status, t.reason, t.destination,
    t.started_at, t.expires_at, t.last_seen, t.emergency_at, t.ended_at, t.battery, l.lat, l.lng
  from public.contacts c
  join public.profiles p on p.id = c.owner_id
  left join lateral (select * from public.trips x where x.user_id = p.id
                     order by (x.status <> 'ended') desc, x.started_at desc limit 1) t on true
  left join lateral (select * from public.locations y where y.trip_id = t.id order by y.id desc limit 1) l on true
  where c.contact_id = auth.uid()
  order by p.name;
$$;

-- Mera email kisi ne add kiya hai lekin code abhi nahi dala gaya.
create or replace function public.waiting_invites() returns setof text
language sql stable security definer set search_path = '' as $$
  select p.name from public.contacts c join public.profiles p on p.id = c.owner_id
  where c.contact_id is null and c.owner_id <> auth.uid() and c.email = (select email from public.profiles where id = auth.uid());
$$;

create or replace function public.stop_watching(person uuid) returns void
language sql security definer set search_path = '' as $$
  delete from public.contacts where owner_id = person and contact_id = auth.uid();
$$;

create or replace function public.has_pin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pins where user_id = auth.uid());
$$;
create or replace function public.has_duress_pin() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.pins where user_id = auth.uid() and duress_hash is not null);
$$;

create or replace function public.set_pin(new_pin text, old_pin text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare p public.pins;
begin
  if auth.uid() is null then raise exception 'login zaroori hai'; end if;
  if new_pin !~ '^[0-9]{4}$' then raise exception 'PIN 4 numbers ka hona chahiye'; end if;
  if exists (select 1 from public.trips where user_id = auth.uid() and status <> 'ended') then
    raise exception 'Safar ke dauran PIN nahi badal sakta';
  end if;
  select * into p from public.pins where user_id = auth.uid();
  if p.pin_hash is not null and (old_pin is null or extensions.crypt(old_pin, p.pin_hash) <> p.pin_hash) then
    perform pg_sleep(1);
    raise exception 'Purana PIN ghalat hai';
  end if;
  if p.duress_hash is not null and extensions.crypt(new_pin, p.duress_hash) = p.duress_hash then
    raise exception 'Ye aap ka dabao wala PIN hai, doosra chunein';
  end if;
  insert into public.pins (user_id, pin_hash) values (auth.uid(), extensions.crypt(new_pin, extensions.gen_salt('bf')))
  on conflict (user_id) do update set pin_hash = excluded.pin_hash;
end $$;

-- Dabao wala PIN: koi zabardasti PIN dalwaye to ye dalein. Safar khatam lagta hai, asal mein alert jata hai.
create or replace function public.set_duress_pin(pin text, duress text) returns void
language plpgsql security definer set search_path = '' as $$
declare saved text;
begin
  if duress !~ '^[0-9]{4}$' then raise exception 'PIN 4 numbers ka hona chahiye'; end if;
  if pin = duress then raise exception 'Dabao wala PIN asli PIN se alag rakhein'; end if;
  if exists (select 1 from public.trips where user_id = auth.uid() and status <> 'ended') then
    raise exception 'Safar ke dauran PIN nahi badal sakta';
  end if;
  select pin_hash into saved from public.pins where user_id = auth.uid();
  if saved is null then raise exception 'Pehle asli PIN banayein'; end if;
  if extensions.crypt(pin, saved) <> saved then
    perform pg_sleep(1);
    raise exception 'Asli PIN ghalat hai';
  end if;
  update public.pins set duress_hash = extensions.crypt(duress, extensions.gen_salt('bf')) where user_id = auth.uid();
end $$;

drop function if exists public.start_trip(numeric, text);
create or replace function public.start_trip(minutes numeric, destination text, record_first boolean default false) returns public.trips
language plpgsql security definer set search_path = '' as $$
declare t public.trips;
begin
  if not public.has_pin() then raise exception 'Pehle PIN banayein'; end if;
  if minutes <= 0 or minutes > 720 then raise exception 'Waqt 12 ghante se kam rakhein'; end if;
  insert into public.trips (user_id, user_name, destination, expires_at, pre_record)
  values (auth.uid(), (select p.name from public.profiles p where p.id = auth.uid()),
          left(start_trip.destination, 100), now() + minutes * interval '1 minute', record_first)
  returning * into t;
  return t;
exception when unique_violation then
  raise exception 'Ek safar pehle se chal raha hai';
end $$;

-- Safar ke baghair SOS. Safar chal raha ho to usi ko emergency banata hai.
create or replace function public.start_sos(why text default 'sos') returns public.trips
language plpgsql security definer set search_path = '' as $$
declare t public.trips;
begin
  if auth.uid() is null then raise exception 'login zaroori hai'; end if;
  if why not in ('sos', 'power_button', 'power_menu') then raise exception 'ghalat wajah'; end if;
  if not public.has_pin() then raise exception 'Pehle PIN banayein'; end if;
  update public.trips set status = 'emergency', reason = why, emergency_at = now()
  where user_id = auth.uid() and status = 'active';
  select * into t from public.trips where user_id = auth.uid() and status = 'emergency';
  if t.id is null then
    insert into public.trips (user_id, user_name, status, reason, emergency_at, expires_at)
    values (auth.uid(), (select p.name from public.profiles p where p.id = auth.uid()), 'emergency', why, now(), now())
    returning * into t;
  end if;
  return t;
end $$;

-- App har 10 second ye bulati hai. Jawab mein trip ka status milta hai.
drop function if exists public.heartbeat(uuid, double precision, double precision, double precision);
create or replace function public.heartbeat(
  trip uuid, lat double precision default null, lng double precision default null,
  accuracy double precision default null, battery int default null
) returns text
language plpgsql security definer set search_path = '' as $$
declare s text;
begin
  update public.trips t set last_seen = now(), battery = coalesce(heartbeat.battery, t.battery)
  where t.id = trip and t.user_id = auth.uid() and t.status <> 'ended' returning t.status into s;
  if s is null then return 'ended'; end if;
  if lat is not null and lng is not null then
    insert into public.locations (trip_id, lat, lng, accuracy) values (trip, lat, lng, accuracy);
  end if;
  return s;
end $$;

-- App se: secret, power_button, power_menu. Website se malik ya ghar wala: stolen.
create or replace function public.trigger_alert(trip uuid, why text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if why not in ('secret', 'stolen', 'sos', 'power_button', 'power_menu') then raise exception 'ghalat wajah'; end if;
  update public.trips set status = 'emergency', reason = why, emergency_at = now()
  where id = trip and status = 'active'
    and (user_id = auth.uid() or (why = 'stolen' and public.can_view(user_id)));
end $$;

-- 'ok', 'duress', 'wrong' ya 'wait'. 5 ghalat PIN par alert, phir har koshish ke beech 1 minute.
create or replace function public.check_pin(trip uuid, pin text) returns text
language plpgsql security definer set search_path = '' as $$
declare p public.pins; t public.trips;
begin
  select * into t from public.trips where id = trip and user_id = auth.uid() and status <> 'ended' for update;
  if t.id is null then return 'gone'; end if;
  if t.wrong_pins >= 5 and t.last_wrong_pin > now() - interval '1 minute' then return 'wait'; end if;
  select * into p from public.pins where user_id = auth.uid();
  if p.pin_hash is not null and extensions.crypt(pin, p.pin_hash) = p.pin_hash then return 'ok'; end if;
  if p.duress_hash is not null and extensions.crypt(pin, p.duress_hash) = p.duress_hash then
    update public.trips set status = 'emergency', reason = 'duress', emergency_at = now() where id = trip and status = 'active';
    return 'duress';
  end if;
  update public.trips set wrong_pins = wrong_pins + 1, last_wrong_pin = now() where id = trip;
  if t.wrong_pins + 1 >= 5 then
    update public.trips set status = 'emergency', reason = 'wrong_pin', emergency_at = now() where id = trip and status = 'active';
  end if;
  return 'wrong';
end $$;

drop function if exists public.end_trip(uuid, text);
create or replace function public.finish_trip(trip uuid, pin text) returns text
language plpgsql security definer set search_path = '' as $$
declare r text := public.check_pin(trip, pin);
begin
  if r = 'ok' then
    update public.trips set status = 'ended', ended_at = now() where id = trip;
    -- Khairiyat rahi to pehle se hui recording ki fehrist mita dein. Files app mitati hai.
    delete from public.evidence e using public.trips t where e.trip_id = trip and t.id = trip and t.emergency_at is null;
  end if;
  return r;
end $$;

create or replace function public.extend_trip(trip uuid, pin text, minutes int) returns text
language plpgsql security definer set search_path = '' as $$
declare r text;
begin
  if minutes not between 1 and 120 then raise exception 'ghalat waqt'; end if;
  r := public.check_pin(trip, pin);
  if r = 'ok' then
    update public.trips set expires_at = greatest(expires_at, now()) + minutes * interval '1 minute', wrong_pins = 0
    where id = trip and status = 'active';
  end if;
  return r;
end $$;

create or replace function public.add_evidence(trip uuid, kind text, path text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if split_part(path, '/', 2) <> trip::text or not public.can_add_file(path) then raise exception 'ijazat nahi'; end if;
  insert into public.evidence (trip_id, kind, path) values (trip, kind, path);
end $$;

-- Pehredar: timer guzar gaya ya 90 second se phone ki khabar nahi, to alert.
create or replace function public.check_trips() returns void
language sql security definer set search_path = '' as $$
  update public.trips
  set status = 'emergency', emergency_at = now(),
      reason = case when expires_at < now() then 'timer' else 'signal_lost' end
  where status = 'active' and (expires_at < now() or last_seen < now() - interval '90 seconds');
$$;

-- ACCOUNT DELETE ---------------------------------------------------------------
-- App pehle begin_delete_account chalati hai (jo files ki list deta hai), files mitati hai,
-- phir delete_my_account. Is se account, safar, location aur saboot sab khatam ho jate hain.
create or replace function public.begin_delete_account() returns setof text
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'Pehle login karein'; end if;
  update public.profiles set deleting_at = now() where id = auth.uid();
  update public.trips set status = 'ended', ended_at = now() where user_id = auth.uid() and status <> 'ended';
  return query select o.name from storage.objects o
    where o.bucket_id = 'evidence' and split_part(o.name, '/', 1) = auth.uid()::text;
end;
$$;

create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.profiles where id = auth.uid() and deleting_at is not null) then
    raise exception 'Pehle account delete ka amal shuru karein';
  end if;
  delete from auth.users where id = auth.uid();
end;
$$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.can_view, public.can_view_trip, public.can_view_evidence, public.can_add_file, public.can_delete_file,
  public.new_code, public.set_name, public.link_contact, public.my_people, public.waiting_invites, public.stop_watching, public.site_url,
  public.has_pin, public.has_duress_pin, public.set_pin, public.set_duress_pin, public.start_trip, public.start_sos, public.heartbeat,
  public.trigger_alert, public.finish_trip, public.extend_trip, public.add_evidence,
  public.begin_delete_account, public.delete_my_account to authenticated;

-- Purane naam wala job hata kar naya (dobara chalane par bhi ek hi job rehta hai).
select cron.unschedule(jobid) from cron.job where jobname = 'safe-trip-pehredar';
select cron.schedule('nigehban-pehredar', '30 seconds', 'select public.check_trips()');

-- 5. PHOTO AUR AUDIO KI JAGAH (private) ------------------------------------

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('evidence', 'evidence', false, 10485760, array['image/jpeg', 'audio/wav'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "upload own evidence" on storage.objects;
create policy "upload own evidence" on storage.objects for insert to authenticated
  with check (bucket_id = 'evidence' and public.can_add_file(name));

drop policy if exists "view evidence" on storage.objects;
create policy "view evidence" on storage.objects for select to authenticated
  using (bucket_id = 'evidence' and public.can_view_evidence(((storage.foldername(name))[2])::uuid));

drop policy if exists "delete safe recording" on storage.objects;
create policy "delete safe recording" on storage.objects for delete to authenticated
  using (bucket_id = 'evidence' and public.can_delete_file(name));

-- 6. LIVE UPDATES ------------------------------------------------------------

do $$
declare t text;
begin
  foreach t in array array['trips', 'locations', 'evidence'] loop
    if not exists (select 1 from pg_publication_tables
                   where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

select 'Nigehban ka database tayyar hai' as natija;
