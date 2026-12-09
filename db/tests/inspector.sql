-- FOOD-109. Подключение выполняется непосредственно от имени inspector.
\set ON_ERROR_STOP on
set search_path to mineev_food, pg_catalog;
do $$
begin
    if current_user <> 'inspector' then
        raise exception 'Сценарий требует подключения как inspector';
    end if;
    if not has_schema_privilege('mineev_food', 'USAGE') or
       not has_schema_privilege('mineev_food', 'CREATE') or
       not has_schema_privilege('information_schema', 'USAGE') or
       not has_schema_privilege('pg_catalog', 'USAGE') then
        raise exception 'Не выданы обязательные права на схемы';
    end if;
    perform 1 from information_schema.tables where table_schema='mineev_food';
    perform 1 from pg_catalog.pg_tables where schemaname='mineev_food';
    perform exts.uuid_generate_v4();
end $$;

-- CALL с автокоммитом проверяет также отложенные триггеры.
call erase_test_data();
call insert_test_data(10);

do $$
declare
    restaurant uuid := (select restaurant_id from mineev_food.restaurant limit 1);
    category uuid := (select product_category_id from product_category limit 1);
    denied_query text;
    attempted_price numeric;
    failed_constraint text;
begin
    if (select count(*) from get_statistic()) <> 10 then
        raise exception 'Статистика после insert_test_data(10) должна вернуть 10 ресторанов';
    end if;
    call add_product(restaurant, category, 'Блюдо аудитора', 1234.56, null, 'доступно', 'Тест');
    if not exists (select 1 from product where restaurant_id=restaurant
        and product_name='Блюдо аудитора' and price=1234.56 and rating is null) then
        raise exception 'add_product не записал блюдо';
    end if;

    begin
        call add_product(restaurant, '00000000-0000-0000-0000-000000000000',
                         'Блюдо', 1000, null, 'доступно', 'Тест');
        raise exception 'Несуществующая категория принята';
    exception when foreign_key_violation then
        get stacked diagnostics failed_constraint = constraint_name;
        if failed_constraint <> 'product_product_category_id_fkey' then raise; end if;
    end;
    foreach attempted_price in array array[-0.001, 8000000, 1000.001, 'NaN'::numeric] loop
        begin
            call add_product(restaurant, category, 'Блюдо', attempted_price, null, 'доступно', 'Тест');
            raise exception 'Цена % принята', attempted_price;
        exception when check_violation then null;
        end;
    end loop;
    begin
        call add_product(restaurant, category, 'Блюдо', 1000, 4.5, 'доступно', 'Тест');
        raise exception 'Начальный рейтинг без отзывов принят';
    exception when check_violation then null;
    end;

    foreach denied_query in array array[
        'select password from mineev_food.client',
        'select phone_number from mineev_food.client',
        'select bank_account from mineev_food.restaurant',
        'select phone_number from mineev_food.courier',
        'select transaction_id from mineev_food.payment',
        'select amount from mineev_food.courier_pay',
        'select secret from mineev_food.acl_future_table'
    ] loop
        begin
            execute denied_query;
            raise exception 'Разрешен доступ к закрытому объекту: %', denied_query;
        exception when insufficient_privilege then null;
        end;
    end loop;
end $$;

call courier_salary();
call courier_salary();
select count(*) as report_months from how_much_money;
call erase_test_data();
call erase_test_data();

do $$
begin
    if exists (select 1 from get_statistic()) or exists (select 1 from how_much_money) then
        raise exception 'После очистки остались данные';
    end if;
end $$;
\echo 'INSPECTOR_OK'
