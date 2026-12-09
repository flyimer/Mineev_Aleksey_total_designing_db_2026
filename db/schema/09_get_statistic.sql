-- FOOD-106. Случайный выбор только из лидеров с одинаковым результатом.
set search_path to mineev_food, pg_catalog;
create function get_statistic()
returns table(restaurant_name varchar, best_product_name varchar, total_amount numeric,
              avg_amount numeric, best_user varchar)
language sql volatile security definer set search_path to pg_catalog, pg_temp
begin atomic
    with delivered as materialized (
        select o.order_id, o.restaurant_id, o.client_id, o.total_amount
        from mineev_food."order" o where o.status = 'доставлен'
    ), product_counts as (
        select d.restaurant_id, os.product_id, sum(os.quantity) as quantity
        from delivered d join mineev_food.order_structure os using (order_id)
        group by d.restaurant_id, os.product_id
    ), product_max as (
        select restaurant_id, max(quantity) as quantity
        from product_counts group by restaurant_id
    ), best_product as (
        select pc.restaurant_id, array_agg(pc.product_id) as candidates
        from product_counts pc join product_max pm using (restaurant_id, quantity)
        group by pc.restaurant_id
    ), client_counts as (
        select restaurant_id, client_id, count(*) as orders, sum(total_amount) as sales
        from delivered group by restaurant_id, client_id
    ), restaurant_totals as (
        select restaurant_id, max(orders) as most_orders, sum(orders) as orders, sum(sales) as sales
        from client_counts group by restaurant_id
    ), best_client as (
        select cc.restaurant_id, array_agg(cc.client_id) as candidates
        from client_counts cc join restaurant_totals rt on rt.restaurant_id = cc.restaurant_id
          and rt.most_orders = cc.orders
        group by cc.restaurant_id
    ), selected_products as materialized (
        select restaurant_id, candidates[1 + floor(random() * cardinality(candidates))::int] as product_id
        from best_product
    ), selected_clients as materialized (
        select restaurant_id, candidates[1 + floor(random() * cardinality(candidates))::int] as client_id
        from best_client
    )
    select r.restaurant_name, p.product_name, coalesce(rt.sales, 0), rt.sales / rt.orders, c.login
    from mineev_food.restaurant r
    left join restaurant_totals rt using (restaurant_id)
    left join selected_products bp using (restaurant_id)
    left join mineev_food.product p on p.product_id = bp.product_id
    left join selected_clients bc on bc.restaurant_id = r.restaurant_id
    left join mineev_food.client c on c.client_id = bc.client_id;
end;
revoke execute on function get_statistic() from public;
