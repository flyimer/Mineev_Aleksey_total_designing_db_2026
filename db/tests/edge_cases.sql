-- Контролируемые данные для проверки пропущенного месяца, пустого ресторана и статистики.
\set ON_ERROR_STOP on
set search_path to mineev_food, pg_catalog, exts;
begin;
call erase_test_data();
call insert_test_data(1);
set constraints all immediate;
set constraints all deferred;

-- Создаем контролируемые заказы и проверяем статистику и пропущенный месяц.
do $$
declare
    v_order "order"%rowtype;
    v_old_order uuid;
    v_address uuid;
    v_restaurant uuid;
    v_gap text:=to_char(current_date-interval '1 month','YYYY-MM');
    v_stats record;
    v_product uuid;
    v_best_name varchar;
    v_login varchar;
    v_old_time timestamp:=date_trunc('month',localtimestamp)-interval '2 months'+interval '1 day';
begin
    select * into v_order from "order" where status='доставлен';
    -- В генераторе value=1 единственная доставка относится к текущему месяцу.
    insert into "order"(courier_id,client_id,address_id,restaurant_id,order_timestamp,delivery_timestamp,
                        order_amount,commission,total_amount,status,description)
    values(v_order.courier_id,v_order.client_id,v_order.address_id,v_order.restaurant_id,v_old_time - interval '1 month',v_old_time,
           v_order.order_amount,v_order.commission,v_order.total_amount,'доставлен','Контрольный заказ прошлого месяца')
    returning order_id into v_old_order;
    insert into order_structure(order_id,product_id,quantity,unit_price)
    select v_old_order,product_id,quantity,unit_price from order_structure where order_id=v_order.order_id;
    insert into address(street,house_number) values('Контрольная улица','1') returning address_id into v_address;
    insert into restaurant(restaurant_name,address_id,description,work_start,work_end,inn,ogrn,bank_account,status)
    values('Контрольный пустой ресторан',v_address,'Тест',time '09:00',time '22:00','1234567890','1234567890123','12345678901234567890','активен') returning restaurant_id into v_restaurant;
    select * into v_stats from get_statistic() where restaurant_name='Контрольный пустой ресторан';
    if not found or v_stats.total_amount<>0 or v_stats.avg_amount is not null
       or v_stats.best_product_name is not null or v_stats.best_user is not null then
        raise exception 'Неверная статистика пустого ресторана';
    end if;
    select * into v_stats from get_statistic() where restaurant_name=(select restaurant_name from restaurant where restaurant_id=v_order.restaurant_id);
    select product_id into v_product from order_structure where order_id=v_order.order_id order by quantity desc limit 1;
    select product_name into v_best_name from product where product_id=v_product;
    select login into v_login from client where client_id=v_order.client_id;
    if v_stats.total_amount is distinct from v_order.total_amount*2 or v_stats.avg_amount is distinct from v_order.total_amount
       or v_stats.best_product_name is distinct from v_best_name or v_stats.best_user is distinct from v_login then
        raise exception 'Неверная агрегация заказов, количеств или клиентов';
    end if;
    -- Ровно три месяца по фактической доставке. Более раннее создание заказа не расширяет отчет.
    if (select count(*) from how_much_money)<>3 or not exists (
        select 1 from how_much_money where year_month=v_gap and sum_no_commission=0 and sum_with_commission=0
        and commission=0 and courier_pay=0 and net_profit=0 and prev_commission=v_order.commission
        and commission_diff=-v_order.commission) then
        raise exception 'Рекурсивный отчет не заполнил пропущенный месяц';
    end if;
end $$;
-- Ничья сразу по двум показателям. На каждом вызове ровно одна строка
-- ресторана, каждый из двух лидеров может быть выбран.
call erase_test_data();
call insert_test_data(2);
do $$
declare
    sample_order "order"%rowtype := (select o from "order" o where status='доставлен' limit 1);
    restaurant_name_to_check varchar := (select restaurant_name from restaurant where restaurant_id=sample_order.restaurant_id);
    target record;
    menu_ids uuid[];
    menu_names varchar[];
    logins varchar[];
    seen_products varchar[] := '{}';
    seen_users varchar[] := '{}';
    subtotal numeric;
    fee numeric;
    new_id uuid;
    stats record;
begin
    select array_agg(product_id order by quantity desc), array_agg(product_name order by quantity desc)
      into menu_ids, menu_names
    from order_structure join product using (product_id)
    where order_id=sample_order.order_id;
    select sum(price * 2) into subtotal from product where product_id = any(menu_ids[1:2]);
    fee := round(subtotal * 0.1, 2);
    update "order" set status='отменён' where order_id=sample_order.order_id;
    for target in
        select c.client_id, c.login, min(ca.address_id::text)::uuid as address_id
        from client c join client_address ca using (client_id)
        group by c.client_id
    loop
        logins := array_append(logins, target.login);
        insert into "order"(courier_id, client_id, address_id, restaurant_id, delivery_timestamp,
                            order_amount, commission, total_amount, status)
        values(sample_order.courier_id, target.client_id, target.address_id, sample_order.restaurant_id,
               localtimestamp, subtotal, fee, subtotal + fee, 'доставлен')
        returning order_id into new_id;
        insert into order_structure(order_id, product_id, quantity)
        values (new_id, menu_ids[1], 2), (new_id, menu_ids[2], 2);
    end loop;

    perform setseed(0.42);
    for draw in 1..40 loop
        select * into strict stats from get_statistic() where restaurant_name=restaurant_name_to_check;
        if stats.best_product_name is null or not (stats.best_product_name = any(menu_names[1:2]))
           or stats.best_user is null or not (stats.best_user = any(logins))
           or stats.total_amount <> 2 * (subtotal + fee) then
            raise exception 'Ничья выбрала не лидера или исказила сумму';
        end if;
        seen_products := array_append(seen_products, stats.best_product_name);
        seen_users := array_append(seen_users, stats.best_user);
    end loop;
    if (select count(distinct name) from unnest(seen_products) as name) <> 2
       or (select count(distinct login) from unnest(seen_users) as login) <> 2 then
        raise exception 'При ничьей должен выбираться каждый из лидеров';
    end if;
end $$;
set constraints all immediate;
select * from get_statistic() order by restaurant_name;
select * from how_much_money order by year_month;
rollback;
\echo 'EDGE_CASES_OK: пустой ресторан, агрегация и пропущенный месяц проверены.'
