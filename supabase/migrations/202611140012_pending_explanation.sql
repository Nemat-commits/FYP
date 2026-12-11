create or replace function public.create_pending_receipt() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.verification_receipts(user_id,client_id,status,reason)
 values(new.user_id,new.client_id,'pending','Private summary saved. Awaiting evidence upload and server verification. No territory is awarded while pending.');
 return new;
end $$;
-- CREATE OR REPLACE retains the already-restricted function privileges.
