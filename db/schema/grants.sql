-- FOOD-109. Роль кластера создается только при отсутствии.
do $$
begin
    if not exists (select 1 from pg_catalog.pg_roles where rolname = 'inspector') then
        create role inspector login password 'NetoSQL2025';
    end if;
end $$;

grant all privileges on schema mineev_food to inspector;
grant usage on schema exts, information_schema, pg_catalog to inspector;
grant execute on function exts.uuid_generate_v4() to inspector;

-- Удаляем широкие ACL предыдущей версии в рабочей схеме, включая будущие объекты.
alter default privileges in schema mineev_food revoke all on tables from inspector;
alter default privileges in schema mineev_food revoke execute on routines from inspector;
revoke all on all tables in schema mineev_food from public, inspector;
revoke execute on all routines in schema mineev_food from public, inspector;
grant select on mineev_food.how_much_money to inspector;
-- Идентификаторы для вызова add_product и чтение публичного меню.
grant select (restaurant_id, restaurant_name) on mineev_food.restaurant to inspector;
grant select (product_category_id, product_category_name) on mineev_food.product_category to inspector;
grant select (product_id, product_name, product_category_id, price, restaurant_id, photo_url, rating, status, description)
    on mineev_food.product to inspector;
grant execute on procedure mineev_food.insert_test_data(integer),
    mineev_food.erase_test_data(), mineev_food.courier_salary(),
    mineev_food.add_product(uuid, uuid, varchar, numeric, numeric, mineev_food.product_status, text, text)
    to inspector;
grant execute on function mineev_food.get_statistic() to inspector;
