-- =========================================================
-- Sohbet - WhatsApp benzeri mesajlaşma uygulaması şeması
-- Supabase SQL Editor'de tek seferde çalıştırılabilir.
-- =========================================================

-- ---------- TABLOLAR ----------
create table if not exists public.profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  username     text unique not null check (username ~ '^[a-z0-9_]{3,20}$'),
  display_name text not null,
  about        text not null default 'Merhaba! Sohbet kullanıyorum.',
  avatar_url   text,
  last_seen    timestamptz not null default now(),
  created_at   timestamptz not null default now()
);

create table if not exists public.chats (
  id              uuid primary key default gen_random_uuid(),
  is_group        boolean not null default false,
  name            text,
  avatar_url      text,
  created_by      uuid references public.profiles(id) on delete set null,
  created_at      timestamptz not null default now(),
  last_message_at timestamptz not null default now()
);

create table if not exists public.chat_members (
  chat_id      uuid not null references public.chats(id) on delete cascade,
  user_id      uuid not null references public.profiles(id) on delete cascade,
  is_admin     boolean not null default false,
  joined_at    timestamptz not null default now(),
  last_read_at timestamptz not null default to_timestamp(0),
  primary key (chat_id, user_id)
);
create index if not exists chat_members_user_idx on public.chat_members(user_id);

create table if not exists public.messages (
  id         bigint generated always as identity primary key,
  chat_id    uuid not null references public.chats(id) on delete cascade,
  sender_id  uuid not null references public.profiles(id) on delete cascade,
  content    text,
  image_url  text,
  created_at timestamptz not null default now(),
  check (coalesce(length(content), 0) > 0 or image_url is not null)
);
create index if not exists messages_chat_idx on public.messages(chat_id, created_at desc);

-- ---------- YARDIMCI FONKSİYONLAR ----------
create or replace function public.is_chat_member(p_chat uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from chat_members where chat_id = p_chat and user_id = auth.uid());
$$;

-- Yeni kullanıcı kaydolunca profil oluştur
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, username, display_name)
  values (
    new.id,
    lower(coalesce(new.raw_user_meta_data->>'username', 'user_' || substr(new.id::text, 1, 8))),
    coalesce(new.raw_user_meta_data->>'display_name', new.raw_user_meta_data->>'username', 'Kullanıcı')
  );
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Mesaj gelince sohbetin son mesaj zamanını güncelle
create or replace function public.touch_chat()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update chats set last_message_at = new.created_at where id = new.chat_id;
  update chat_members set last_read_at = new.created_at
    where chat_id = new.chat_id and user_id = new.sender_id;
  return new;
end $$;

drop trigger if exists on_message_created on public.messages;
create trigger on_message_created after insert on public.messages
  for each row execute function public.touch_chat();

-- Birebir sohbet bul ya da oluştur
create or replace function public.get_or_create_dm(other_user uuid)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_chat uuid;
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  if other_user = auth.uid() then raise exception 'cannot chat with yourself'; end if;

  select c.id into v_chat
  from chats c
  join chat_members a on a.chat_id = c.id and a.user_id = auth.uid()
  join chat_members b on b.chat_id = c.id and b.user_id = other_user
  where c.is_group = false
  limit 1;

  if v_chat is null then
    insert into chats (is_group, created_by) values (false, auth.uid()) returning id into v_chat;
    insert into chat_members (chat_id, user_id) values (v_chat, auth.uid()), (v_chat, other_user);
  end if;
  return v_chat;
end $$;

-- Grup oluştur
create or replace function public.create_group(group_name text, member_ids uuid[])
returns uuid language plpgsql security definer set search_path = public as $$
declare v_chat uuid;
begin
  if auth.uid() is null then raise exception 'not authenticated'; end if;
  insert into chats (is_group, name, created_by) values (true, group_name, auth.uid()) returning id into v_chat;
  insert into chat_members (chat_id, user_id, is_admin) values (v_chat, auth.uid(), true);
  insert into chat_members (chat_id, user_id)
    select v_chat, m from unnest(member_ids) m where m <> auth.uid()
    on conflict do nothing;
  return v_chat;
end $$;

-- Sohbet listesi (son mesaj + okunmamış sayısı ile)
create or replace function public.my_chats()
returns table (
  chat_id uuid, is_group boolean, title text, avatar_url text, other_user_id uuid,
  last_message text, last_message_sender uuid, last_message_at timestamptz, unread_count bigint
) language sql stable security definer set search_path = public as $$
  select
    c.id,
    c.is_group,
    case when c.is_group then c.name else op.display_name end,
    case when c.is_group then c.avatar_url else op.avatar_url end,
    op.id,
    case when lm.id is null then null
         when lm.content is null or lm.content = '' then '📷 Fotoğraf'
         else lm.content end,
    lm.sender_id,
    coalesce(lm.created_at, c.created_at),
    (select count(*) from messages m
       where m.chat_id = c.id and m.created_at > me.last_read_at and m.sender_id <> auth.uid())
  from chat_members me
  join chats c on c.id = me.chat_id
  left join lateral (
    select p.* from chat_members o join profiles p on p.id = o.user_id
    where o.chat_id = c.id and o.user_id <> auth.uid() and not c.is_group
    limit 1
  ) op on true
  left join lateral (
    select * from messages m where m.chat_id = c.id order by m.created_at desc limit 1
  ) lm on true
  where me.user_id = auth.uid()
  order by coalesce(lm.created_at, c.created_at) desc;
$$;

-- Sohbeti okundu işaretle
create or replace function public.mark_read(p_chat uuid)
returns void language sql security definer set search_path = public as $$
  update chat_members set last_read_at = now() where chat_id = p_chat and user_id = auth.uid();
$$;

-- ---------- GÜVENLİK (RLS) ----------
alter table public.profiles     enable row level security;
alter table public.chats        enable row level security;
alter table public.chat_members enable row level security;
alter table public.messages     enable row level security;

drop policy if exists "profiles read"   on public.profiles;
drop policy if exists "profiles update" on public.profiles;
create policy "profiles read"   on public.profiles for select to authenticated using (true);
create policy "profiles update" on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "chats read"   on public.chats;
drop policy if exists "chats update" on public.chats;
create policy "chats read"   on public.chats for select to authenticated using (public.is_chat_member(id));
create policy "chats update" on public.chats for update to authenticated
  using (public.is_chat_member(id)) with check (public.is_chat_member(id));

drop policy if exists "members read"  on public.chat_members;
drop policy if exists "members leave" on public.chat_members;
create policy "members read"  on public.chat_members for select to authenticated using (public.is_chat_member(chat_id));
create policy "members leave" on public.chat_members for delete to authenticated using (user_id = auth.uid());

drop policy if exists "messages read"   on public.messages;
drop policy if exists "messages send"   on public.messages;
drop policy if exists "messages delete" on public.messages;
create policy "messages read" on public.messages for select to authenticated using (public.is_chat_member(chat_id));
create policy "messages send" on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and public.is_chat_member(chat_id));
create policy "messages delete" on public.messages for delete to authenticated using (sender_id = auth.uid());

-- ---------- GERÇEK ZAMANLI ----------
alter table public.messages     replica identity full;
alter table public.chat_members replica identity full;
do $$ begin
  begin alter publication supabase_realtime add table public.messages;     exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.chat_members; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.chats;        exception when duplicate_object then null; end;
end $$;

-- ---------- DOSYA DEPOSU (fotoğraflar, profil resimleri) ----------
insert into storage.buckets (id, name, public) values ('media', 'media', true)
  on conflict (id) do nothing;

drop policy if exists "media upload" on storage.objects;
drop policy if exists "media read"   on storage.objects;
create policy "media upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'media' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "media read" on storage.objects for select using (bucket_id = 'media');

-- Kayıt ekranında kullanıcı adı müsait mi kontrolü (giriş yapmadan çağrılabilir)
create or replace function public.username_available(p_username text)
returns boolean language sql stable security definer set search_path = public as $$
  select not exists (select 1 from profiles where username = lower(p_username));
$$;
grant execute on function public.username_available(text) to anon, authenticated;

-- ---------- TABLO İZİNLERİ ----------
-- (Yeni Supabase projelerinde tablolara erişim izni otomatik verilmiyor.
--  Satır bazında kim neyi görebilir, yukarıdaki RLS kuralları belirler.)
grant usage on schema public to anon, authenticated;
grant select, update on public.profiles     to authenticated;
grant select, update on public.chats        to authenticated;
grant select, delete on public.chat_members to authenticated;
grant select, insert, delete on public.messages to authenticated;
