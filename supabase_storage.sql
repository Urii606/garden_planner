-- Виконати у Supabase -> SQL Editor для навчального проєкту.
-- Методичка дозволяє публічний bucket і навчальне завантаження без Supabase Auth.
begin;
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('plant-photos', 'plant-photos', true, 5242880,
  array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update set public = true, file_size_limit = 5242880,
  allowed_mime_types = excluded.allowed_mime_types;

-- Прибираємо лише старий обмежувальний guard цього Garden Planner bucket.
drop policy if exists garden_photo_owner_guard on storage.objects;
drop policy if exists lab6_photo_read on storage.objects;
drop policy if exists lab6_photo_upload on storage.objects;
create policy lab6_photo_read on storage.objects for select to anon, authenticated
using (bucket_id = 'plant-photos');
create policy lab6_photo_upload on storage.objects for insert to anon, authenticated
with check (bucket_id = 'plant-photos' and (storage.foldername(name))[1] = 'users');
commit;
