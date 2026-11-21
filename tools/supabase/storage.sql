-- Preparation only: run manually in your Supabase SQL editor after replacing
-- YOUR_FIREBASE_PROJECT_ID below. No Firebase resource or plan changes.
begin;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('plant-photos', 'plant-photos', false, 5242880,
        array['image/jpeg', 'image/png', 'image/gif', 'image/webp'])
on conflict (id) do update set
  public = false,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Firebase UIDs are text. auth.uid() attempts a UUID cast and is unsuitable.
-- Issuer/audience checks also prevent subject collisions with other providers.
create or replace function public.garden_photo_owner(object_name text)
returns boolean
language sql stable security invoker
set search_path = ''
as $$
  select
    (auth.jwt()->>'aud') = 'YOUR_FIREBASE_PROJECT_ID'
    and (auth.jwt()->>'iss') =
        'https://securetoken.google.com/' || (auth.jwt()->>'aud')
    and (auth.jwt()->>'sub') is not null
    and (auth.jwt()->>'sub') <> ''
    and (auth.jwt()->>'sub') = (storage.foldername(object_name))[2]
    and (storage.foldername(object_name))[1] = 'users'
    and (storage.foldername(object_name))[3] = 'plants'
    and array_length(storage.foldername(object_name), 1) = 4
    and (storage.foldername(object_name))[4] not in ('', '.', '..')
    and storage.filename(object_name) not in ('', '.', '..')
    and position(chr(92) in object_name) = 0
    and object_name !~ '[[:cntrl:]]';
$$;

drop policy if exists garden_photo_owner_guard on storage.objects;
create policy garden_photo_owner_guard on storage.objects
as restrictive for all to public
using (bucket_id <> 'plant-photos' or public.garden_photo_owner(name))
with check (bucket_id <> 'plant-photos' or public.garden_photo_owner(name));

drop policy if exists garden_photo_select on storage.objects;
create policy garden_photo_select on storage.objects
for select to authenticated using (bucket_id = 'plant-photos');

drop policy if exists garden_photo_insert on storage.objects;
create policy garden_photo_insert on storage.objects
for insert to authenticated with check (bucket_id = 'plant-photos');

drop policy if exists garden_photo_delete on storage.objects;
create policy garden_photo_delete on storage.objects
for delete to authenticated using (bucket_id = 'plant-photos');

-- Replacements always use new object names, so UPDATE/upsert is unnecessary.
commit;
