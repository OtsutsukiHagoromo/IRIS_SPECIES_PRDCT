-- Trip Split: shared group-expense ledger.
-- Everything lives in the private schema `trip_split` (not exposed over the API).
-- The browser reaches it only through the SECURITY DEFINER functions public.ts_*,
-- each of which requires the trip's secret key.
-- All money is stored as integer minor units (paise / satang): amt_c, paid, exact parts.
-- Split weights (equal / shares / percent) are stored as integers x100.

create schema if not exists trip_split;
revoke all on schema trip_split from public, anon, authenticated;

create table if not exists trip_split.trips (
  id          uuid primary key default gen_random_uuid(),
  key         text not null unique check (key ~ '^[A-Za-z0-9_-]{20,64}$'),
  title       text not null default 'Trip' check (char_length(title) between 1 and 80),
  base        text not null default 'INR' check (base ~ '^[A-Z]{3,5}$'),
  rates       jsonb not null default '{}'::jsonb,
  people      jsonb not null default '[]'::jsonb,
  version     int  not null default 1,
  last_op     text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table if not exists trip_split.expenses (
  trip_id     uuid not null references trip_split.trips(id) on delete cascade,
  id          text not null check (id ~ '^[A-Za-z0-9_-]{1,40}$'),
  kind        text not null check (kind in ('expense','payment')),
  d           date not null,
  descr       text not null check (char_length(descr) between 1 and 120),
  cat         text not null check (char_length(cat) between 1 and 40),
  amt_c       bigint not null check (amt_c > 0 and amt_c <= 1000000000),
  cur         text not null check (cur ~ '^[A-Z]{3,5}$'),
  paid        jsonb not null,
  mode        text not null check (mode in ('equal','shares','exact','percent')),
  parts       jsonb not null,
  version     int  not null default 1,
  last_op     text,
  created_by  text,
  updated_by  text,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  deleted_at  timestamptz,
  primary key (trip_id, id)
);

create table if not exists trip_split.audit (
  id          bigserial primary key,
  trip_id     uuid not null references trip_split.trips(id) on delete cascade,
  expense_id  text,
  action      text not null,
  who         text,
  before      jsonb,
  after       jsonb,
  at          timestamptz not null default now()
);
create index if not exists audit_trip_at on trip_split.audit (trip_id, at desc);

alter table trip_split.trips    enable row level security;
alter table trip_split.expenses enable row level security;
alter table trip_split.audit    enable row level security;

-- ---------- helpers ----------
create or replace function trip_split._trip(p_key text, p_lock boolean default false)
returns trip_split.trips language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips;
begin
  if p_lock then
    select * into t from trip_split.trips where key = p_key for update;
  else
    select * into t from trip_split.trips where key = p_key;
  end if;
  if not found then raise exception 'trip_not_found' using errcode = 'P0002'; end if;
  return t;
end $$;

create or replace function trip_split._is_int(v jsonb)
returns boolean language sql immutable set search_path = '' as $$
  select jsonb_typeof(v) = 'number' and (v::text)::numeric = trunc((v::text)::numeric)
$$;

create or replace function trip_split._person_ids(t trip_split.trips)
returns text[] language sql stable set search_path = '' as $$
  select coalesce(array_agg(p->>'id' order by o), '{}') from jsonb_array_elements(t.people) with ordinality as x(p, o)
$$;

-- owed cents per person: identical algorithm to the browser (floor, then leftover cents one each, in people order)
create or replace function trip_split._owed(p_mode text, p_amt bigint, p_parts jsonb, p_order text[])
returns table(pid text, c bigint) language plpgsql immutable set search_path = '' as $$
declare k text; w bigint; s bigint := 0; used bigint := 0; left_c bigint; ids text[] := '{}'; ws bigint[] := '{}'; fs bigint[] := '{}'; i int;
begin
  foreach k in array p_order loop
    if p_parts ? k then ids := ids || k; ws := ws || (p_parts->>k)::bigint; end if;
  end loop;
  if p_mode = 'exact' then
    for i in 1..coalesce(array_length(ids,1),0) loop pid := ids[i]; c := ws[i]; return next; end loop;
    return;
  end if;
  for i in 1..coalesce(array_length(ids,1),0) loop s := s + ws[i]; end loop;
  if s <= 0 then return; end if;
  for i in 1..array_length(ids,1) loop fs := fs || ((p_amt * ws[i]) / s); used := used + fs[i]; end loop;
  left_c := p_amt - used;
  for i in 1..array_length(ids,1) loop
    if left_c > 0 and ws[i] > 0 then fs[i] := fs[i] + 1; left_c := left_c - 1; end if;
  end loop;
  for i in 1..array_length(ids,1) loop pid := ids[i]; c := fs[i]; return next; end loop;
end $$;

-- true only for a real calendar date in YYYY-MM-DD form
create or replace function trip_split._valid_date(s text)
returns boolean language plpgsql immutable set search_path = '' as $$
begin
  if s is null or s !~ '^\d{4}-\d{2}-\d{2}$' then return false; end if;
  perform s::date; return true;
exception when others then return false;
end $$;
revoke all on function trip_split._valid_date(text) from public, anon, authenticated;

-- validate + normalise an incoming expense; raises 'invalid: ...'
create or replace function trip_split._clean(t trip_split.trips, e jsonb)
returns jsonb language plpgsql stable set search_path = '' as $$
declare ids text[] := trip_split._person_ids(t); k text; v jsonb; s bigint := 0; n int := 0;
  amt bigint; kind text; mode text; cur text; parts jsonb := '{}'::jsonb; paid jsonb := '{}'::jsonb;
begin
  kind := coalesce(e->>'kind','expense');
  if coalesce(kind,'') not in ('expense','payment') then raise exception 'invalid: kind'; end if;
  if not trip_split._is_int(e->'amt_c') then raise exception 'invalid: amount must be whole paise/satang'; end if;
  amt := (e->>'amt_c')::bigint;
  if amt <= 0 or amt > 1000000000 then raise exception 'invalid: amount out of range'; end if;
  cur := e->>'cur';
  if cur is null or not (t.rates ? cur or cur = t.base) then raise exception 'invalid: unknown currency %', cur; end if;
  mode := e->>'mode';
  if coalesce(mode,'') not in ('equal','shares','exact','percent') then raise exception 'invalid: split mode'; end if;
  if not trip_split._valid_date(e->>'d') then raise exception 'invalid: date'; end if;
  if coalesce(btrim(e->>'descr'),'') = '' then raise exception 'invalid: description required'; end if;

  if jsonb_typeof(e->'paid') <> 'object' then raise exception 'invalid: paid'; end if;
  for k, v in select * from jsonb_each(e->'paid') loop
    if not (k = any(ids)) then raise exception 'invalid: unknown payer %', k; end if;
    if not trip_split._is_int(v) or (v::text)::bigint < 0 then raise exception 'invalid: payer amount'; end if;
    if (v::text)::bigint > 0 then paid := paid || jsonb_build_object(k, (v::text)::bigint); s := s + (v::text)::bigint; end if;
  end loop;
  if s <> amt then raise exception 'invalid: payers add up to % not %', s, amt; end if;

  if jsonb_typeof(e->'parts') <> 'object' then raise exception 'invalid: parts'; end if;
  s := 0;
  for k, v in select * from jsonb_each(e->'parts') loop
    if not (k = any(ids)) then raise exception 'invalid: unknown person %', k; end if;
    if not trip_split._is_int(v) or (v::text)::bigint < 0 or (v::text)::bigint > 1000000000 then raise exception 'invalid: split value'; end if;
    if (v::text)::bigint > 0 then
      parts := parts || jsonb_build_object(k, case when mode = 'equal' then 100 else (v::text)::bigint end);
      s := s + (v::text)::bigint; n := n + 1;
    end if;
  end loop;
  if n = 0 then raise exception 'invalid: nobody to split with'; end if;
  if mode = 'exact' and s <> amt then raise exception 'invalid: exact amounts add up to % not %', s, amt; end if;
  if mode = 'percent' and s <> 10000 then raise exception 'invalid: percentages must total 100'; end if;
  if mode = 'shares' then
    for k, v in select * from jsonb_each(parts) loop
      if (v::text)::bigint > 1000000 then raise exception 'invalid: too many shares'; end if;
    end loop;
  end if;
  if kind = 'payment' then
    if mode <> 'exact' or (select count(*) from jsonb_object_keys(paid)) <> 1 or n <> 1
       or exists (select 1 from jsonb_object_keys(paid) a where parts ? a) then
      raise exception 'invalid: a payment is from one person to one other person';
    end if;
  end if;
  return jsonb_build_object('kind',kind,'d',e->>'d','descr',left(btrim(e->>'descr'),120),
    'cat',left(coalesce(nullif(btrim(e->>'cat'),''),'General'),40),'amt_c',amt,'cur',cur,
    'paid',paid,'mode',mode,'parts',parts);
end $$;

create or replace function trip_split._row(x trip_split.expenses)
returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('id',x.id,'kind',x.kind,'d',x.d,'descr',x.descr,'cat',x.cat,'amt_c',x.amt_c,'cur',x.cur,
    'paid',x.paid,'mode',x.mode,'parts',x.parts,'version',x.version,'created_by',x.created_by,'updated_by',x.updated_by,
    'created_at',x.created_at,'updated_at',x.updated_at,'deleted_at',x.deleted_at)
$$;

create or replace function trip_split._trip_json(t trip_split.trips)
returns jsonb language sql immutable set search_path = '' as $$
  select jsonb_build_object('title',t.title,'base',t.base,'rates',t.rates,'people',t.people,'version',t.version,'updated_at',t.updated_at)
$$;

-- ---------- public API (anon-callable, key-gated) ----------
create or replace function public.ts_get(p_key text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key); ids text[]; bal jsonb;
begin
  ids := trip_split._person_ids(t);
  select coalesce(jsonb_object_agg(cur, m), '{}'::jsonb) into bal from (
    select cur, jsonb_object_agg(pid, net) m from (
      select cur, pid, sum(c) net from (
        select e.cur, p.key pid, (p.value::text)::bigint c from trip_split.expenses e, jsonb_each(e.paid) p
          where e.trip_id = t.id and e.deleted_at is null
        union all
        select e.cur, o.pid, -o.c from trip_split.expenses e, trip_split._owed(e.mode, e.amt_c, e.parts, ids) o
          where e.trip_id = t.id and e.deleted_at is null
      ) a group by cur, pid
    ) b group by cur
  ) z;
  return jsonb_build_object(
    'trip', trip_split._trip_json(t),
    'expenses', coalesce((select jsonb_agg(trip_split._row(e) order by e.d desc, e.created_at desc) from trip_split.expenses e where e.trip_id = t.id and e.deleted_at is null), '[]'::jsonb),
    'deleted', coalesce((select jsonb_agg(r) from (select trip_split._row(e) r from trip_split.expenses e where e.trip_id = t.id and e.deleted_at is not null order by e.deleted_at desc limit 100) q), '[]'::jsonb),
    'balances', bal,
    'server_time', now());
end $$;

create or replace function public.ts_save_expense(p_key text, p_exp jsonb, p_expected int, p_who text, p_op text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key); cur_row trip_split.expenses; c jsonb; eid text := p_exp->>'id'; r trip_split.expenses; v_exists boolean;
begin
  if eid is null or eid !~ '^[A-Za-z0-9_-]{1,40}$' then raise exception 'invalid: id'; end if;
  select * into cur_row from trip_split.expenses where trip_id = t.id and id = eid for update;
  v_exists := found;
  if v_exists and cur_row.last_op = p_op then return trip_split._row(cur_row); end if;  -- retry of an applied write
  if v_exists and (p_expected is null or cur_row.version <> p_expected or cur_row.deleted_at is not null) then
    raise exception 'conflict' using detail = trip_split._row(cur_row)::text;
  end if;
  if not v_exists and p_expected is not null then raise exception 'conflict' using detail = 'deleted'; end if;
  c := trip_split._clean(t, p_exp);
  if not v_exists then
    insert into trip_split.expenses (trip_id,id,kind,d,descr,cat,amt_c,cur,paid,mode,parts,version,last_op,created_by,updated_by)
    values (t.id,eid,c->>'kind',(c->>'d')::date,c->>'descr',c->>'cat',(c->>'amt_c')::bigint,c->>'cur',c->'paid',c->>'mode',c->'parts',1,p_op,left(p_who,40),left(p_who,40))
    returning * into r;
    insert into trip_split.audit(trip_id,expense_id,action,who,after) values (t.id,eid,'add',left(p_who,40),trip_split._row(r));
  else
    update trip_split.expenses set kind=c->>'kind', d=(c->>'d')::date, descr=c->>'descr', cat=c->>'cat', amt_c=(c->>'amt_c')::bigint,
      cur=c->>'cur', paid=c->'paid', mode=c->>'mode', parts=c->'parts', version=version+1, last_op=p_op, updated_by=left(p_who,40), updated_at=now()
    where trip_id = t.id and id = eid returning * into r;
    insert into trip_split.audit(trip_id,expense_id,action,who,before,after) values (t.id,eid,'edit',left(p_who,40),trip_split._row(cur_row),trip_split._row(r));
  end if;
  return trip_split._row(r);
end $$;

create or replace function public.ts_delete_expense(p_key text, p_id text, p_expected int, p_who text, p_op text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key); x trip_split.expenses; r trip_split.expenses;
begin
  select * into x from trip_split.expenses where trip_id = t.id and id = p_id for update;
  if not found then raise exception 'conflict' using detail = 'missing'; end if;
  if x.last_op = p_op then return trip_split._row(x); end if;
  if x.deleted_at is not null or p_expected is null or x.version <> p_expected then raise exception 'conflict' using detail = trip_split._row(x)::text; end if;
  update trip_split.expenses set deleted_at = now(), version = version + 1, last_op = p_op, updated_by = left(p_who,40), updated_at = now()
    where trip_id = t.id and id = p_id returning * into r;
  insert into trip_split.audit(trip_id,expense_id,action,who,before) values (t.id,p_id,'delete',left(p_who,40),trip_split._row(x));
  return trip_split._row(r);
end $$;

create or replace function public.ts_restore_expense(p_key text, p_id text, p_who text, p_op text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key); x trip_split.expenses; r trip_split.expenses;
begin
  select * into x from trip_split.expenses where trip_id = t.id and id = p_id for update;
  if not found then raise exception 'conflict' using detail = 'missing'; end if;
  if x.last_op = p_op or x.deleted_at is null then return trip_split._row(x); end if;
  perform trip_split._clean(t, trip_split._row(x));  -- still valid with today's people & currencies
  update trip_split.expenses set deleted_at = null, version = version + 1, last_op = p_op, updated_by = left(p_who,40), updated_at = now()
    where trip_id = t.id and id = p_id returning * into r;
  insert into trip_split.audit(trip_id,expense_id,action,who,after) values (t.id,p_id,'restore',left(p_who,40),trip_split._row(r));
  return trip_split._row(r);
end $$;

create or replace function public.ts_save_trip(p_key text, p_trip jsonb, p_expected int, p_who text, p_op text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key, true); r trip_split.trips; p jsonb; k text; v jsonb;
  new_ids text[] := '{}'; names text[] := '{}'; v_base text; v_rates jsonb := '{}'::jsonb; used text;
begin
  if t.last_op = p_op then return trip_split._trip_json(t); end if;
  if p_expected is null or t.version <> p_expected then raise exception 'conflict' using detail = trip_split._trip_json(t)::text; end if;
  if coalesce(btrim(p_trip->>'title'),'') = '' or char_length(p_trip->>'title') > 80 then raise exception 'invalid: trip name'; end if;
  v_base := coalesce(p_trip->>'base', t.base);
  if v_base !~ '^[A-Z]{3,5}$' then raise exception 'invalid: base currency'; end if;
  if jsonb_typeof(p_trip->'people') <> 'array' then raise exception 'invalid: people'; end if;
  for p in select * from jsonb_array_elements(p_trip->'people') loop
    if coalesce(p->>'id','') !~ '^[A-Za-z0-9_-]{1,40}$' or p->>'id' = any(new_ids) then raise exception 'invalid: person id'; end if;
    if coalesce(btrim(p->>'name'),'') = '' or char_length(p->>'name') > 40 then raise exception 'invalid: person name'; end if;
    if lower(btrim(p->>'name')) = any(names) then raise exception 'invalid: two people named %', p->>'name'; end if;
    new_ids := new_ids || (p->>'id'); names := names || lower(btrim(p->>'name'));
  end loop;
  -- removed people must not be on any expense (deleted ones included, they can be restored)
  select string_agg(q, ', ') into used from unnest(trip_split._person_ids(t)) q
    where not (q = any(new_ids)) and exists (select 1 from trip_split.expenses e where e.trip_id = t.id and (e.paid ? q or e.parts ? q));
  if used is not null then raise exception 'invalid: cannot remove someone who is on an expense'; end if;
  -- people who stay keep their relative order (leftover-cent rounding follows it); new people go at the end
  if (select coalesce(array_agg(q order by i), '{}') from unnest(trip_split._person_ids(t)) with ordinality a(q,i) where q = any(new_ids))
     is distinct from
     (select coalesce(array_agg(q order by i), '{}') from unnest(new_ids) with ordinality a(q,i) where q = any(trip_split._person_ids(t))) then
    raise exception 'invalid: people cannot be re-ordered';
  end if;
  if jsonb_typeof(p_trip->'rates') <> 'object' then raise exception 'invalid: rates'; end if;
  for k, v in select * from jsonb_each(p_trip->'rates') loop
    if k !~ '^[A-Z]{3,5}$' or jsonb_typeof(v) <> 'number' or (v::text)::numeric <= 0 or (v::text)::numeric > 1000000 then raise exception 'invalid: rate for %', k; end if;
    v_rates := v_rates || jsonb_build_object(k, v);
  end loop;
  v_rates := v_rates || jsonb_build_object(v_base, 1);
  select string_agg(distinct e.cur, ', ') into used from trip_split.expenses e where e.trip_id = t.id and not (v_rates ? e.cur);
  if used is not null then raise exception 'invalid: currency % is still used by expenses', used; end if;
  update trip_split.trips set title = btrim(p_trip->>'title'), base = v_base, rates = v_rates,
    people = (select coalesce(jsonb_agg(jsonb_build_object('id', x->>'id', 'name', btrim(x->>'name'))), '[]'::jsonb) from jsonb_array_elements(p_trip->'people') x),
    version = version + 1, last_op = p_op, updated_at = now()
  where id = t.id returning * into r;
  insert into trip_split.audit(trip_id,action,who,before,after) values (t.id,'trip',left(p_who,40),trip_split._trip_json(t),trip_split._trip_json(r));
  return trip_split._trip_json(r);
end $$;

create or replace function public.ts_history(p_key text, p_limit int default 200)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare t trip_split.trips := trip_split._trip(p_key);
begin
  return coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'expense_id',a.expense_id,'action',a.action,'who',a.who,'before',a.before,'after',a.after,'at',a.at) order by a.at desc)
    from (select * from trip_split.audit where trip_id = t.id order by at desc limit least(greatest(p_limit,1),500)) a), '[]'::jsonb);
end $$;

create or replace function public.ts_create_trip(p_title text, p_people jsonb, p_base text, p_rates jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare k text := replace(gen_random_uuid()::text,'-','') || substr(replace(gen_random_uuid()::text,'-',''),1,8); t trip_split.trips;
begin
  if (select count(*) from trip_split.trips where created_at > now() - interval '1 hour') >= 30 then
    raise exception 'invalid: too many new trips right now, try again later';
  end if;
  insert into trip_split.trips(key, title, base, rates, people) values (k, 'Trip', 'INR', '{"INR":1}'::jsonb, '[]'::jsonb) returning * into t;
  perform public.ts_save_trip(k, jsonb_build_object('title',coalesce(nullif(btrim(p_title),''),'Trip'),'base',coalesce(p_base,'INR'),'rates',coalesce(p_rates,'{}'::jsonb),'people',coalesce(p_people,'[]'::jsonb)), 1, 'setup', 'create-'||k);
  return jsonb_build_object('key', k);
end $$;

revoke all on function public.ts_get(text), public.ts_save_expense(text,jsonb,int,text,text), public.ts_delete_expense(text,text,int,text,text),
  public.ts_restore_expense(text,text,text,text), public.ts_save_trip(text,jsonb,int,text,text), public.ts_history(text,int),
  public.ts_create_trip(text,jsonb,text,jsonb) from public;
grant execute on function public.ts_get(text), public.ts_save_expense(text,jsonb,int,text,text), public.ts_delete_expense(text,text,int,text,text),
  public.ts_restore_expense(text,text,text,text), public.ts_save_trip(text,jsonb,int,text,text), public.ts_history(text,int),
  public.ts_create_trip(text,jsonb,text,jsonb) to anon, authenticated;
revoke all on all functions in schema trip_split from public, anon, authenticated;

