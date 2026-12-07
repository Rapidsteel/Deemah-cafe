-- Run ONCE on a fresh Supabase project. Do not use a service-role key in the browser.
begin;
create table public.staff (user_id uuid primary key references auth.users(id) on delete cascade);
create table public.categories (id text primary key, name_en text not null check(length(name_en) between 1 and 160), name_ar text not null check(length(name_ar) between 1 and 160));
create table public.products (id text primary key, category_id text not null references public.categories(id), name_en text not null check(length(name_en) between 1 and 160), name_ar text not null check(length(name_ar) between 1 and 160), description_en text not null default '', description_ar text not null default '', image_url text not null default '' check(image_url='' or image_url like 'https://%'), available boolean not null default true);
create table public.orders (id uuid primary key default gen_random_uuid(), number bigint generated always as identity unique, tracking_token uuid not null unique default gen_random_uuid(), created_at timestamptz not null default now(), customer text not null default '', table_note text not null default '', items jsonb not null, status text not null default 'received' check(status in ('received','preparing','ready','completed','cancelled')));
alter table public.staff enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
revoke all on public.staff, public.categories, public.products, public.orders from anon, authenticated;
create function public.is_admin() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from public.staff where user_id=auth.uid()) $$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;
grant select on public.categories,public.products to anon,authenticated;
grant insert,update on public.categories,public.products to authenticated;
grant select on public.orders to authenticated;
create policy category_read on public.categories for select using(true);
create policy product_read on public.products for select using(true);
create policy category_insert on public.categories for insert to authenticated with check(public.is_admin());
create policy category_update on public.categories for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy product_insert on public.products for insert to authenticated with check(public.is_admin());
create policy product_update on public.products for update to authenticated using(public.is_admin()) with check(public.is_admin());
create policy staff_orders on public.orders for select to authenticated using(public.is_admin());
-- Restrict direct order writes. Only validated RPCs can insert or change status.
create function public.submit_order(p_items jsonb,p_customer text,p_table text) returns jsonb language plpgsql security definer set search_path='' as $$
declare line jsonb; p public.products%rowtype; clean jsonb:='[]'::jsonb; opts jsonb; qty int; count_qty int:=0; o public.orders%rowtype;
begin
 if jsonb_typeof(p_items) is distinct from 'array' then raise exception 'Invalid order'; end if;
 if jsonb_array_length(p_items) not between 1 and 30 or length(coalesce(p_customer,''))>80 or length(coalesce(p_table,''))>80 then raise exception 'Invalid order'; end if;
 for line in select value from jsonb_array_elements(p_items) loop
  if jsonb_typeof(line) is distinct from 'object' or jsonb_typeof(line->'qty') is distinct from 'number' or coalesce(line->>'qty','') !~ '^[0-9]{1,2}$' then raise exception 'Invalid item'; end if;
  qty:=(line->>'qty')::int; count_qty:=count_qty+qty;
  if qty not between 1 and 20 or count_qty>100 then raise exception 'Invalid quantity'; end if;
  select * into p from public.products where id=line->>'id' and available for share;
  if not found then raise exception 'Item unavailable'; end if;
  opts:=coalesce(line->'options','{}'::jsonb);
  if jsonb_typeof(opts) is distinct from 'object' or length(opts::text)>600 then raise exception 'Invalid options'; end if;
  if exists(select 1 from jsonb_each(opts) as x(k,v) where k not in ('size','sugar','milk','notes') or jsonb_typeof(v)<>'string') then raise exception 'Invalid options'; end if;
  if (opts ? 'size' and opts->>'size' not in ('regular','large')) or (opts ? 'sugar' and opts->>'sugar' not in ('regular','none','less')) or (opts ? 'milk' and opts->>'milk' not in ('none','regular','oat')) or length(coalesce(opts->>'notes',''))>160 then raise exception 'Invalid options'; end if;
  if p.category_id<>'drinks' and (opts ?| array['size','sugar','milk']) then raise exception 'Invalid options'; end if;
  clean:=clean||jsonb_build_array(jsonb_build_object('id',p.id,'name_en',p.name_en,'name_ar',p.name_ar,'qty',qty,'options',opts));
 end loop;
 insert into public.orders(customer,table_note,items) values(coalesce(p_customer,''),coalesce(p_table,''),clean) returning * into o;
 return jsonb_build_object('number',o.number,'tracking_token',o.tracking_token,'status',o.status,'created_at',o.created_at);
end $$;
create function public.track_order(p_token uuid) returns jsonb language sql stable security definer set search_path='' as $$ select jsonb_build_object('number',number,'status',status,'created_at',created_at) from public.orders where tracking_token=p_token $$;
create function public.set_order_status(p_id uuid,p_status text) returns void language plpgsql security definer set search_path='' as $$ begin if not public.is_admin() then raise exception 'Forbidden'; end if; if p_status is null or p_status not in ('received','preparing','ready','completed','cancelled') then raise exception 'Invalid status'; end if; update public.orders set status=p_status where id=p_id; if not found then raise exception 'Order not found'; end if; end $$;
revoke all on function public.submit_order(jsonb,text,text),public.track_order(uuid),public.set_order_status(uuid,text) from public;
grant execute on function public.submit_order(jsonb,text,text),public.track_order(uuid) to anon,authenticated;
grant execute on function public.set_order_status(uuid,text) to authenticated;
insert into public.categories values ('drinks','Drinks','مشروبات'),('sweets','Sweets','حلويات');
insert into public.products(id,name_en,name_ar,description_en,description_ar,category_id,image_url,available) values
('espresso','Espresso','إسبريسو','Rich & bold','غني وقوي','drinks','https://images.unsplash.com/photo-1497636577773-f1231844b336?auto=format&fit=crop&w=600&q=80',true),
('lungo','Lungo','لونغو','Smooth & extended','ناعم وممتد','drinks','https://images.unsplash.com/photo-1509042239860-f550ce710b93?auto=format&fit=crop&w=600&q=80',true),
('green-tea','Green Tea','شاي أخضر','Light & refreshing','خفيف ومنعش','drinks','https://images.unsplash.com/photo-1515823064-d6e0c04616a7?auto=format&fit=crop&w=600&q=80',true),
('black-coffee','Black Coffee','قهوة سوداء','Bold & aromatic','قوية وعطرية','drinks','https://images.unsplash.com/photo-1442512595331-e89e73853f31?auto=format&fit=crop&w=600&q=80',true),
('kitkat','KitKat','كيت كات','Crunchy favorite','مقرمش ولذيذ','sweets','https://images.unsplash.com/photo-1553452118-45f0d7e9d7b2?auto=format&fit=crop&w=600&q=80',true),
('biscuit','Biscuit','بسكويت','Buttery & crisp','هش بالزبدة','sweets','https://images.unsplash.com/photo-1509440159596-0249088772ff?auto=format&fit=crop&w=600&q=80',true),
('cake','Cake','كيك','Soft & indulgent','ناعم ولذيذ','sweets','https://images.unsplash.com/photo-1578985545062-69928b1d9587?auto=format&fit=crop&w=600&q=80',true),
('cream-caramel','Cream Caramel','كريم كراميل','Velvety smooth','ناعم وكريمي','sweets','https://images.unsplash.com/photo-1488477181946-6428a0291840?auto=format&fit=crop&w=600&q=80',true),
('chocolate','Chocolate','شوكولاتة','Rich cocoa bite','كاكاو غني','sweets','https://images.unsplash.com/photo-1511381939415-e44015466834?auto=format&fit=crop&w=600&q=80',true),
('donut','Donut','دونات','Soft glazed treat','طرية ومغطاة بالسكر','sweets','https://images.unsplash.com/photo-1551024601-bec78aea704b?auto=format&fit=crop&w=600&q=80',true);
commit;
