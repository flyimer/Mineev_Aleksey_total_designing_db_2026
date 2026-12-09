-- FOOD-102. Каждая порция связывает только собственные записи.
set search_path to mineev_food, pg_catalog;
create procedure insert_test_data(value integer)
language plpgsql security definer set search_path to pg_catalog, pg_temp as $$
declare
    batch text := exts.uuid_generate_v4()::text;
    now_at timestamp := localtimestamp;
    month_start timestamp := date_trunc('month', now_at);
    oldest_at timestamp := greatest(now_at - interval '180 days', now_at - interval '6 months');
    clients uuid[] := '{}';
    couriers uuid[] := '{}';
    couriers_on_delivery uuid[] := '{}';
    categories uuid[] := '{}';
    restaurants uuid[] := '{}';
    home_addresses uuid[] := '{}';
    courier_statuses mineev_food.courier_status[] := enum_range(null::mineev_food.courier_status);
    restaurant_statuses mineev_food.restaurant_status[] := enum_range(null::mineev_food.restaurant_status);
    product_statuses mineev_food.product_status[] := enum_range(null::mineev_food.product_status);
    order_statuses mineev_food.order_status[] := enum_range(null::mineev_food.order_status);
    payment_statuses mineev_food.payment_status[] := enum_range(null::mineev_food.payment_status);
    payment_types mineev_food.payment_type[] := enum_range(null::mineev_food.payment_type);
    review_types mineev_food.review_entity_type[] := enum_range(null::mineev_food.review_entity_type);
    new_client uuid;
    new_courier uuid;
    new_category uuid;
    new_address uuid;
    new_restaurant uuid;
    new_product uuid;
    new_order uuid;
    work_status mineev_food.courier_status;
    menu_ids uuid[];
    menu_prices numeric[];
    order_products uuid[];
    order_quantities numeric[];
    order_client uuid;
    order_courier uuid;
    created_at timestamp;
    delivered_at timestamp;
    period_start timestamp;
    period_end timestamp;
    month_offset integer;
    client_index integer;
    first_dish integer;
    dish_count integer;
    dish_index integer;
    price_amount numeric;
    subtotal numeric;
    service_fee numeric;
    payment_total numeric;
begin
    if value is null or value < 1 then
        raise exception 'value должно быть положительным целым числом' using errcode = '22023';
    end if;

    -- Справочники и все четыре адреса доставки каждого клиента.
    for i in 1..value loop
        loop
            insert into mineev_food.client (login, password, phone_number)
            values ('client_' || batch || '_' || i, md5(random()::text),
                    '+7' || lpad(floor(random() * 10000000000)::bigint::text, 10, '0'))
            on conflict (phone_number) do nothing
            returning client_id into new_client;
            exit when found;
        end loop;
        clients := array_append(clients, new_client);

        work_status := courier_statuses[1 + (i::bigint + 1) % cardinality(courier_statuses)];
        insert into mineev_food.courier (
            last_name, first_name, patronymic, phone_number, status, hire_date, dismissal_date
        ) values (
            (array['Иванов','Петров','Сидорова','Смирнов'])[1 + (i - 1) % 4],
            (array['Иван','Петр','Анна','Алексей'])[1 + (i - 1) % 4],
            (array['Иванович','Сергеевич',null,'Алексеевич'])[1 + (i - 1) % 4],
            '+7' || lpad(floor(random() * 10000000000)::bigint::text, 10, '0'),
            work_status, oldest_at::date, case when work_status = 'уволен' then current_date end
        ) returning courier_id into new_courier;
        couriers := array_append(couriers, new_courier);
        if work_status = 'на_доставке' then
            couriers_on_delivery := array_append(couriers_on_delivery, new_courier);
        end if;

        insert into mineev_food.product_category (product_category_name)
        values ((array['Пицца','Салаты','Горячие блюда','Десерты','Напитки'])[1 + (i - 1) % 5]
                || ' ' || left(batch, 8) || '-' || i)
        returning product_category_id into new_category;
        categories := array_append(categories, new_category);

        insert into mineev_food.address (street, house_number)
        values ('Ресторанная ' || batch, i::text) returning address_id into new_address;
        insert into mineev_food.restaurant (
            restaurant_name, address_id, description, work_start, work_end, inn, ogrn, bank_account, status
        ) values (
            'Ресторан ' || left(batch, 8) || '-' || i, new_address, 'Тестовый ресторан',
            time '09:00', time '23:00', lpad(i::text, 10, '0'), lpad(i::text, 13, '0'),
            lpad(i::text, 20, '0'), restaurant_statuses[1 + (i - 1) % cardinality(restaurant_statuses)]
        ) returning restaurant_id into new_restaurant;
        restaurants := array_append(restaurants, new_restaurant);

        for unit in 1..4 loop
            insert into mineev_food.address (street, house_number, apartment_office)
            values ('Жилая ' || batch, i::text, unit::text) returning address_id into new_address;
            home_addresses := array_append(home_addresses, new_address);
            insert into mineev_food.client_address (client_id, address_id) values (new_client, new_address);
        end loop;
    end loop;

    for i in 1..value loop
        menu_ids := '{}';
        menu_prices := '{}';
        -- В меню пять блюд, три доступны для генерации заказов.
        for dish in 1..5 loop
            price_amount := 500 + floor(random() * 401)::int;
            insert into mineev_food.product (
                product_name, product_category_id, price, restaurant_id, status, description, photo_url
            ) values (
                (array['Пицца','Салат','Паста','Суп','Десерт'])[dish] || ' ' || i,
                categories[1 + (i::bigint + dish - 2) % value], price_amount, restaurants[i],
                product_statuses[greatest(1, dish - 2)], 'Тестовое блюдо',
                case when dish % 2 = 0 then 'https://example.test/menu/' || batch || '/' || i || '/' || dish end
            ) returning product_id into new_product;
            menu_ids := array_append(menu_ids, new_product);
            menu_prices := array_append(menu_prices, price_amount);
        end loop;

        -- По заказу на каждый статус. Доставленный заказ дает три отзыва
        -- на блюда, один на ресторан и один на заказ.
        for stage in 1..cardinality(order_statuses) loop
            client_index := 1 + (i::bigint + stage - 2) % value;
            order_client := clients[client_index];
            order_courier := case stage
                when 3 then couriers_on_delivery[1 + (i - 1) % cardinality(couriers_on_delivery)]
                when 4 then couriers[case when i = 1 then 1 else 1 + floor(random() * value)::int end]
            end;

            if stage <= 3 then
                -- Незавершенные заказы относятся к последним двум часам.
                period_start := now_at - interval '2 hours';
                period_end := now_at;
            else
                month_offset := case when i = 1 and stage = 4 then 0 else (i::bigint + stage - 2) % 6 end;
                period_start := greatest(oldest_at, month_start - month_offset * interval '1 month');
                period_end := least(now_at, month_start + (1 - month_offset) * interval '1 month'
                                             - interval '1 microsecond');
            end if;
            created_at := period_start + (period_end - period_start) * random();
            delivered_at := case when stage = 4 then least(created_at + interval '40 minutes', period_end) end;

            dish_count := (array[1, 2, 2, 3, 2])[stage];
            first_dish := floor(random() * 3)::int;
            order_products := '{}';
            order_quantities := '{}';
            subtotal := 0;
            for position in 1..dish_count loop
                dish_index := 1 + (first_dish + position - 1) % 3;
                order_products := array_append(order_products, menu_ids[dish_index]);
                order_quantities := array_append(order_quantities,
                    case when position = 1 then 2 when position = 2 then 1.5 else 1 end);
                subtotal := subtotal + menu_prices[dish_index] * order_quantities[position];
            end loop;
            service_fee := round(subtotal * 0.10, 2);
            payment_total := subtotal + service_fee;

            insert into mineev_food."order" (
                courier_id, client_id, address_id, restaurant_id, order_timestamp, delivery_timestamp,
                order_amount, commission, total_amount, status, description
            ) values (
                order_courier, order_client, home_addresses[(client_index - 1) * 4 + 1 + (stage - 1) % 4],
                restaurants[i], created_at, delivered_at, subtotal, service_fee, payment_total,
                order_statuses[stage], 'Тестовый заказ ' || i || '-' || stage
            ) returning order_id into new_order;

            insert into mineev_food.order_structure (order_id, product_id, quantity)
            select new_order, item.product_id, item.quantity
            from unnest(order_products, order_quantities) as item(product_id, quantity);

            -- 5N заказов и 5N попыток по BR-11.7, по одному успеху
            -- на каждый заказ, как требует чек-лист к генератору.
            insert into mineev_food.payment (
                order_id, payment_type, amount, transaction_id, transaction_timestamp, status
            ) values (
                new_order, payment_types[1 + (stage - 1) % cardinality(payment_types)],
                payment_total, exts.uuid_generate_v4(), created_at, payment_statuses[1]
            );

            if stage = 4 then
                insert into mineev_food.review (client_id, review_timestamp, entity_id, entity_type, order_id, description, rating)
                select order_client, delivered_at, target.entity_id, target.entity_type,
                       new_order, 'Тестовый отзыв', 1 + floor(random() * 5)::int
                from (
                    select unnest(order_products) as entity_id, review_types[1] as entity_type
                    union all select restaurants[i], review_types[2]
                    union all select new_order, review_types[3]
                ) as target;
            end if;
        end loop;
    end loop;

    -- Текущий и пять предыдущих месяцев. Сетка включает и нулевые выплаты.
    -- Ставка каждого месяца получается из числа доставок предыдущего месяца.
    with deliveries as (
        select courier_id, date_trunc('month', delivery_timestamp) as delivery_month,
               count(*) as delivery_count, sum(commission) as commission_sum
        from mineev_food."order"
        where courier_id = any(couriers) and status = 'доставлен'
        group by courier_id, date_trunc('month', delivery_timestamp)
    ), month_rates as (
        select c.courier_id, m.pay_month, coalesce(d.commission_sum, 0) as commission_sum,
               case
                   when d.delivery_count > 500 then 0.5
                   when d.delivery_count > 250 then 0.3
                   when d.delivery_count > 150 then 0.2
                   else 0.1
               end as next_rate
        from unnest(couriers) as c(courier_id)
        cross join generate_series(month_start - interval '5 months', month_start, interval '1 month') as m(pay_month)
        left join deliveries d on d.courier_id = c.courier_id and d.delivery_month = m.pay_month
    ), history as (
        select courier_id, pay_month, commission_sum, next_rate,
               lag(next_rate, 1, 0.1) over (partition by courier_id order by pay_month) as used_rate
        from month_rates
    ), payments as (
        insert into mineev_food.courier_pay (year, month, courier_id, amount, coefficient_used)
        select extract(year from pay_month), extract(month from pay_month), courier_id,
               round(commission_sum * used_rate, 2), used_rate
        from history
        returning courier_id, year, month
    )
    update mineev_food.courier c
    set coefficient = h.next_rate
    from history h
    join payments p on p.courier_id = h.courier_id and p.year = extract(year from h.pay_month)
                  and p.month = extract(month from h.pay_month)
    where c.courier_id = h.courier_id and h.pay_month = month_start and c.status <> 'уволен'
      and c.coefficient is distinct from h.next_rate;
end $$;
revoke execute on procedure insert_test_data(integer) from public;
