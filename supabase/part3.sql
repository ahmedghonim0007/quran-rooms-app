-- people list: only the same gender, never closed accounts
drop policy if exists profiles_read_same_gender on profiles;
create policy profiles_read_same_gender on profiles for select to authenticated
  using (id = auth.uid() or (gender = my_gender() and closed = false));

drop policy if exists profiles_insert_self on profiles;
create policy profiles_insert_self on profiles for insert to authenticated
  with check (id = auth.uid());

drop policy if exists profiles_update_self on profiles;
create policy profiles_update_self on profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists follows_own on follows;
create policy follows_own on follows for all to authenticated
  using (follower_id = auth.uid()) with check (follower_id = auth.uid());

drop policy if exists threads_participant on threads;
create policy threads_participant on threads for select to authenticated
  using (a_id = auth.uid() or b_id = auth.uid());

drop policy if exists threads_create on threads;
create policy threads_create on threads for insert to authenticated
  with check (a_id = auth.uid() or b_id = auth.uid());

drop policy if exists messages_read on messages;
create policy messages_read on messages for select to authenticated
  using (in_thread(thread_id));

drop policy if exists messages_send on messages;
create policy messages_send on messages for insert to authenticated
  with check (sender_id = auth.uid() and in_thread(thread_id));

drop policy if exists reports_insert on reports;
create policy reports_insert on reports for insert to authenticated
  with check (reporter_id = auth.uid());

drop policy if exists config_read on app_config;
create policy config_read on app_config for select to authenticated using (true);
