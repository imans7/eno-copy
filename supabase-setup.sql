-- Jalankan di Supabase > SQL Editor
create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  full_name text not null,
  wa_number text not null unique,
  school text,
  role text not null default 'user' check (role in ('user','admin')),
  created_at timestamptz default now()
);
create table public.settings (
  id int primary key default 1 check (id = 1),
  data jsonb not null default '{}'
);
insert into public.settings (id, data) values (1, '{}');

create function public.is_admin() returns boolean language sql security definer set search_path = public as
$$ select exists (select 1 from profiles where id = auth.uid() and role = 'admin') $$;

-- profil dibuat otomatis saat daftar; peran SELALU 'user' (admin hanya lewat SQL di bawah)
create function public.handle_new_user() returns trigger language plpgsql security definer set search_path = public as
$$ begin
  insert into profiles (id, full_name, wa_number, school)
  values (new.id, new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'wa_number',
          nullif(trim(new.raw_user_meta_data->>'school'), ''));
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function handle_new_user();

alter table public.profiles enable row level security;
alter table public.settings enable row level security;
create policy "baca profil sendiri" on public.profiles for select using (auth.uid() = id);
create policy "admin baca semua profil" on public.profiles for select using (public.is_admin());
create policy "login baca tarif" on public.settings for select to authenticated using (true);
create policy "admin ubah tarif" on public.settings for all using (public.is_admin()) with check (public.is_admin());

-- Jadikan akun admin (setelah akun itu mendaftar di aplikasi), ganti nomornya:
-- update public.profiles set role = 'admin' where wa_number = '6281234567890';
