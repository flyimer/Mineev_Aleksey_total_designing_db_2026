-- FOOD-103. Порядок удаления обратен зависимостям FK.
set search_path to mineev_food, pg_catalog;
create procedure erase_test_data()
language plpgsql security definer set search_path to pg_catalog, pg_temp as $$
begin
    delete from mineev_food.review;
    delete from mineev_food.payment;
    delete from mineev_food.order_structure;
    delete from mineev_food."order";
    delete from mineev_food.courier_pay;
    delete from mineev_food.product;
    delete from mineev_food.restaurant;
    delete from mineev_food.client_address;
    delete from mineev_food.product_category;
    delete from mineev_food.courier;
    delete from mineev_food.client;
    delete from mineev_food.address;
end $$;
revoke execute on procedure erase_test_data() from public;
