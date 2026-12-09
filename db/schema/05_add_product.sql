-- FOOD-104. Ошибки FK, CHECK и NOT NULL возвращает PostgreSQL с именем ограничения.
set search_path to mineev_food, pg_catalog;
create procedure add_product(
    p_restaurant_id uuid,
    p_product_category_id uuid,
    p_name varchar,
    p_price numeric,
    p_rating numeric,
    p_status product_status,
    p_description text,
    p_photo_url text default null
)
language sql security definer set search_path to pg_catalog, pg_temp
begin atomic
    insert into mineev_food.product (
        restaurant_id, product_category_id, product_name, price, rating, status, description, photo_url
    ) values (
        p_restaurant_id, p_product_category_id, p_name, p_price, p_rating, p_status, p_description, p_photo_url
    );
end;
revoke execute on procedure add_product(uuid, uuid, varchar, numeric, numeric, product_status, text, text) from public;
