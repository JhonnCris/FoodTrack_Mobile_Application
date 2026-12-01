alter table public.foods add column image_path text;

insert into storage.buckets(id, name, public, file_size_limit, allowed_mime_types)
values (
  'food-images',
  'food-images',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do nothing;

create policy "read shared food image files" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'food-images');
create policy "upload own food image files" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'food-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
create policy "manage own food image files" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'food-images'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
