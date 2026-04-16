-- ============================================================
-- بسم الله الرحمن الرحيم
-- schema.sql -- منصة السرد
-- شغّله بعد drop_all.sql مباشرة
-- ============================================================

-- ============================================================
-- 1. EXTENSIONS
-- ============================================================
create extension if not exists "pgcrypto";
create extension if not exists "pg_trgm";

-- ============================================================
-- 2. ENUMS
-- ============================================================
create type org_status as enum (
  'pending', 'active', 'suspended', 'rejected'
);
create type org_plan as enum (
  'free', 'standard', 'premium'
);
create type session_status as enum (
  'draft', 'active', 'closed', 'archived'
);
create type user_role as enum (
  'super_admin', 'org_admin', 'supervisor', 'teacher'
);
create type invite_role as enum (
  'supervisor', 'teacher'
);
create type attendance_status as enum (
  'present', 'late', 'excused', 'absent'
);
create type import_source as enum (
  'csv_upload', 'google_sheets', 'manual'
);
create type import_status as enum (
  'pending', 'processing', 'done', 'failed'
);

-- ============================================================
-- 3. TABLES
-- ============================================================

create table organizations (
  id           uuid primary key default gen_random_uuid(),
  name         text not null,
  city         text,
  manager_name text,
  email        text unique not null,
  phone        text,
  status       org_status not null default 'pending',
  plan         org_plan   not null default 'free',
  approved_by  uuid,
  approved_at  timestamptz,
  notes        text,
  created_at   timestamptz not null default now()
);

create table sessions (
  id           uuid primary key default gen_random_uuid(),
  org_id       uuid not null references organizations(id) on delete cascade,
  name         text not null,
  year         text,
  status       session_status not null default 'draft',
  settings     jsonb not null default '{
    "partsDivisions": 2,
    "mistakeDeduction": 0.5,
    "warningDeduction": 0.25,
    "passingScorePerSection": 7,
    "showTrackInSelection": true,
    "hideHalaqasAndUseTracksOnly": false,
    "requireFailReason": false,
    "whatsappTemplate": ""
  }'::jsonb,
  track_configs jsonb not null default '[]'::jsonb,
  starts_at    date,
  ends_at      date,
  created_at   timestamptz not null default now(),
  unique(org_id, name)
);

create table invite_links (
  id          uuid primary key default gen_random_uuid(),
  org_id      uuid not null references organizations(id) on delete cascade,
  session_id  uuid not null references sessions(id) on delete cascade,
  token       text unique not null default encode(gen_random_bytes(24), 'base64url'),
  role        invite_role not null default 'teacher',
  halaqa_name text,
  is_active   boolean not null default true,
  uses_count  integer not null default 0,
  max_uses    integer,
  expires_at  timestamptz,
  created_by  uuid,
  created_at  timestamptz not null default now()
);

create table users (
  id                   uuid primary key,
  org_id               uuid references organizations(id) on delete set null,
  full_name            text,
  role                 user_role not null default 'teacher',
  halaqa_restriction   text,
  created_at           timestamptz not null default now()
);

create table students (
  id             uuid primary key default gen_random_uuid(),
  org_id         uuid not null references organizations(id) on delete cascade,
  session_id     uuid not null references sessions(id) on delete cascade,
  external_id    text,
  name           text not null,
  track          text,
  halaqa         text,
  guardian_phone text,
  student_phone  text,
  parts_count    integer not null default 0,
  created_at     timestamptz not null default now(),
  unique(org_id, session_id, name, halaqa)
);

create table records (
  id           uuid primary key default gen_random_uuid(),
  student_id   uuid not null references students(id) on delete cascade,
  org_id       uuid not null references organizations(id) on delete cascade,
  session_id   uuid not null references sessions(id) on delete cascade,
  teacher_name text,
  sections     jsonb not null default '[]'::jsonb,
  record_date  date not null default current_date,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique(student_id, session_id)
);

create table attendance (
  id          uuid primary key default gen_random_uuid(),
  student_id  uuid not null references students(id) on delete cascade,
  org_id      uuid not null references organizations(id) on delete cascade,
  session_id  uuid not null references sessions(id) on delete cascade,
  halaqa_id   text,
  status      attendance_status not null,
  recorded_at timestamptz not null default now(),
  unique(student_id, session_id)
);

create table import_jobs (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid not null references organizations(id) on delete cascade,
  session_id    uuid not null references sessions(id) on delete cascade,
  source_type   import_source not null,
  file_url      text,
  sheets_url    text,
  status        import_status not null default 'pending',
  total_rows    integer,
  imported_rows integer,
  errors        jsonb default '[]'::jsonb,
  created_by    uuid,
  created_at    timestamptz not null default now()
);

create table lookup_logs (
  id            uuid primary key default gen_random_uuid(),
  org_id        uuid references organizations(id) on delete cascade,
  session_id    uuid references sessions(id) on delete cascade,
  raw_query     text,
  normalized    text,
  results_count integer,
  recorded_at   timestamptz not null default now()
);

create table platform_settings (
  key        text primary key,
  value      text not null default '',
  updated_at timestamptz default now()
);

-- ============================================================
-- 4. INDEXES
-- ============================================================
create index idx_students_org_session  on students(org_id, session_id);
create index idx_students_halaqa       on students(org_id, session_id, halaqa);
create index idx_students_name_trgm    on students using gin (name gin_trgm_ops);
create index idx_students_guardian     on students(guardian_phone);
create index idx_records_student       on records(student_id, session_id);
create index idx_attendance_student    on attendance(student_id, session_id);
create index idx_sessions_org          on sessions(org_id, status);
create index idx_invite_token          on invite_links(token) where is_active = true;

-- ============================================================
-- 5. TRIGGER: updated_at
-- ============================================================
create or replace function set_updated_at()
returns trigger language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger trg_records_updated_at
  before update on records
  for each row execute function set_updated_at();

-- ============================================================
-- 6. ROW LEVEL SECURITY
-- ============================================================
alter table organizations    enable row level security;
alter table sessions         enable row level security;
alter table invite_links     enable row level security;
alter table users            enable row level security;
alter table students         enable row level security;
alter table records          enable row level security;
alter table attendance       enable row level security;
alter table import_jobs      enable row level security;
alter table lookup_logs      enable row level security;
alter table platform_settings enable row level security;

-- organizations
create policy "super_admin_orgs" on organizations
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_admin_read_own" on organizations
  for select using (
    id = (select org_id from users where id = auth.uid())
  );

-- sessions
create policy "super_admin_sessions" on sessions
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_sessions" on sessions
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- students
create policy "super_admin_students" on students
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_students" on students
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- records
create policy "super_admin_records" on records
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_records" on records
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- attendance
create policy "super_admin_attendance" on attendance
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_attendance" on attendance
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- invite_links: القراءة العامة للتحقق من التوكن
create policy "public_read_invite" on invite_links
  for select using (is_active = true);
create policy "org_admin_manage_invites" on invite_links
  for all using (
    org_id = (select org_id from users where id = auth.uid())
    and (select role from users where id = auth.uid()) in ('org_admin','super_admin')
  );

-- users: كل شخص يرى بياناته فقط، super_admin يرى الكل
create policy "read_own_user" on users
  for select using (
    id = auth.uid()
    or exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "super_admin_users" on users
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );

-- platform_settings: قراءة للجميع، كتابة لـ super_admin
create policy "public_read_settings" on platform_settings
  for select using (true);
create policy "super_admin_write_settings" on platform_settings
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );

-- import_jobs
create policy "super_admin_imports" on import_jobs
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_imports" on import_jobs
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- lookup_logs
create policy "super_admin_logs" on lookup_logs
  for all using (
    exists (select 1 from users where id = auth.uid() and role = 'super_admin')
  );
create policy "org_member_logs" on lookup_logs
  for all using (
    org_id = (select org_id from users where id = auth.uid())
  );

-- ============================================================
-- 7. FUNCTIONS
-- ============================================================
create or replace function validate_invite(p_token text)
returns json language sql stable security definer as $$
  select json_build_object(
    'valid',        true,
    'org_id',       il.org_id,
    'session_id',   il.session_id,
    'role',         il.role,
    'halaqa',       il.halaqa_name,
    'org_name',     o.name,
    'session_name', s.name
  )
  from invite_links il
  join organizations o on o.id = il.org_id
  join sessions s      on s.id = il.session_id
  where il.token    = p_token
    and il.is_active = true
    and (il.expires_at is null or il.expires_at > now())
    and (il.max_uses   is null or il.uses_count < il.max_uses)
    and o.status = 'active'
    and s.status = 'active'
  limit 1;
$$;

create or replace function lookup_student(p_query text, p_session_id uuid)
returns json language plpgsql security definer as $$
declare
  v_norm text;
  v_result json;
begin
  v_norm := regexp_replace(p_query, '[^0-9]', '', 'g');
  if length(v_norm) > 9 then v_norm := right(v_norm, 9); end if;
  select json_agg(row_to_json(t)) into v_result
  from (
    select st.id, st.name, st.halaqa, st.track,
           st.guardian_phone, st.student_phone, st.parts_count,
           r.sections,
           a.status as attendance_status
    from students st
    left join records    r on r.student_id = st.id and r.session_id = p_session_id
    left join attendance a on a.student_id = st.id and a.session_id = p_session_id
    where st.session_id = p_session_id
      and (
        st.external_id = p_query
        or regexp_replace(st.guardian_phone,'[^0-9]','','g') like '%' || v_norm
        or regexp_replace(st.student_phone, '[^0-9]','','g') like '%' || v_norm
      )
    limit 10
  ) t;
  return coalesce(v_result, '[]'::json);
end;
$$;

-- ============================================================
-- 8. PLATFORM SETTINGS -- قيم افتراضية
-- ============================================================
insert into platform_settings (key, value) values
  ('auto_approve',   'false'),
  ('admin_wa_phone', ''),
  ('wa_template',
'السلام عليكم ورحمة الله،

أبشر {مدير_المجمع}،

تم تفعيل منصة السرد لـ *{اسم_المجمع}* 🎉

رابط برنامج السرد الخاص بمجمعكم:
{الرابط}

وزّع الرابط على المسمعين عند بدء جلسات السرد.

مع التوفيق والتيسير 🤍')
on conflict (key) do nothing;

-- ============================================================
-- 9. SUPER ADMIN
-- الخطوة:
--   أ) اذهب إلى Authentication → Users → Add user
--   ب) أدخل بريدك وكلمة مرور واحفظ الـ UUID
--   ج) ضع الـ UUID هنا بدل PASTE_YOUR_UUID_HERE ثم شغّل
-- ============================================================
insert into users (id, full_name, role)
values (
  'PASTE_YOUR_UUID_HERE',   -- ← استبدل هذا بالـ UUID من Authentication → Users
  'مشرف المنصة',
  'super_admin'
)
on conflict (id) do update
  set role      = 'super_admin',
      full_name = excluded.full_name;

-- ============================================================
-- 10. تحقق نهائي
-- ============================================================
select
  (select count(*) from organizations)   as orgs,
  (select count(*) from users)           as users,
  (select count(*) from platform_settings) as settings,
  u.role
from users u
where u.role = 'super_admin'
limit 1;
