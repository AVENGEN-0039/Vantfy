-- Run this in Supabase SQL Editor. Start with empty product/order tables.
create extension if not exists pgcrypto;
create table if not exists public.profiles(id uuid primary key references auth.users(id) on delete cascade, name text not null, email text, phone text, role text not null check(role in ('customer','seller')), created_at timestamptz default now());
create table if not exists public.products(id uuid primary key default gen_random_uuid(), seller_id uuid not null references public.profiles(id) on delete cascade, seller_name text, name text not null, price numeric(14,2) not null check(price>0), shop_name text not null, location text not null, stock boolean not null default true, fulfilment text not null check(fulfilment in ('deliver','pickup')), image_url text, created_at timestamptz default now());
create table if not exists public.orders(id uuid primary key default gen_random_uuid(), product_id uuid not null references public.products(id) on delete restrict, product_name text not null, price numeric(14,2) not null, buyer_id uuid not null references public.profiles(id), buyer_name text, seller_id uuid not null references public.profiles(id), seller_name text, location text not null, fulfilment text not null check(fulfilment in ('deliver','pickup')), status text not null default 'pending' check(status in ('pending','accepted','rejected','done')), created_at timestamptz default now());
create index if not exists products_location_created on public.products(location,created_at desc);create index if not exists orders_buyer_created on public.orders(buyer_id,created_at desc);create index if not exists orders_seller_created on public.orders(seller_id,created_at desc);
alter table public.profiles enable row level security;alter table public.products enable row level security;alter table public.orders enable row level security;
create policy "profiles visible to authenticated" on public.profiles for select to authenticated using(true);
create policy "users create own profile" on public.profiles for insert to authenticated with check(auth.uid()=id);
create policy "users update own profile" on public.profiles for update to authenticated using(auth.uid()=id) with check(auth.uid()=id);
create policy "products public read" on public.products for select to anon,authenticated using(true);
create policy "sellers create own products" on public.products for insert to authenticated with check(auth.uid()=seller_id and exists(select 1 from public.profiles p where p.id=auth.uid() and p.role='seller'));
create policy "sellers update own products" on public.products for update to authenticated using(auth.uid()=seller_id) with check(auth.uid()=seller_id);
create policy "sellers delete own products" on public.products for delete to authenticated using(auth.uid()=seller_id);
create policy "buyers and sellers read own orders" on public.orders for select to authenticated using(auth.uid()=buyer_id or auth.uid()=seller_id);
create policy "buyers create orders" on public.orders for insert to authenticated with check(auth.uid()=buyer_id and exists(select 1 from public.products p where p.id=product_id and p.seller_id=seller_id));
create policy "seller updates order status" on public.orders for update to authenticated using(auth.uid()=seller_id) with check(auth.uid()=seller_id);
-- Storage bucket for product images. Public reads, authenticated sellers can upload into their own UUID folder.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) values('product-images','product-images',true,5242880,array['image/jpeg','image/png','image/webp']) on conflict(id) do nothing;
create policy "product images public read" on storage.objects for select using(bucket_id='product-images');
create policy "seller upload own images" on storage.objects for insert to authenticated with check(bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text);
create policy "seller update own images" on storage.objects for update to authenticated using(bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text) with check(bucket_id='product-images' and (storage.foldername(name))[1]=auth.uid()::text);
-- Enable Realtime for live product and order updates (ignore if already included).
alter publication supabase_realtime add table public.products;
alter publication supabase_realtime add table public.orders;
