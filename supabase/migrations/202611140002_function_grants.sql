-- Supabase may also have explicit per-role default EXECUTE privileges.
-- Trigger functions are invoked by triggers, never directly by API callers.
alter default privileges in schema public revoke execute on functions from anon, authenticated;
revoke all on function public.handle_new_user() from public, anon, authenticated;
revoke all on function public.create_pending_receipt() from public, anon, authenticated;
