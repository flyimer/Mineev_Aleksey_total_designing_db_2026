-- Запуск владельцем схемы перед inspector.sql в отдельной тестовой БД.
\set ON_ERROR_STOP on
begin;
-- grants.sql должен сохранять свойства роли, даже если они отличаются от начальных.
alter role inspector password 'test-existing-inspector-password';
create temporary table expected_inspector as
select rolpassword, rolcanlogin from pg_authid where rolname = 'inspector';
\ir ../schema/grants.sql
do $$
begin
    if not exists (select 1 from pg_authid p join pg_temp.expected_inspector e
                   on p.rolpassword = e.rolpassword and p.rolcanlogin = e.rolcanlogin
                   where p.rolname = 'inspector') then
        raise exception 'grants.sql изменил учетную запись inspector';
    end if;
end $$;
rollback;
-- Объект появляется уже после выдачи прав.
create table if not exists mineev_food.acl_future_table (secret integer);
\echo 'INSPECTOR_SETUP_OK'
