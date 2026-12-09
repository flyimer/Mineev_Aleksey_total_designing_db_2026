-- FOOD-102 C.9, FOOD-106 H.1–H.3. Отдельный нагрузочный сценарий.
\set ON_ERROR_STOP on
set search_path to mineev_food, pg_catalog, exts;
begin;
call erase_test_data();
call insert_test_data(100);
-- Проверяем повторную генерацию и итоговый объем данных.
do $$
begin
    for i in 1..10 loop
        call insert_test_data(10);
    end loop;
    if (select count(*) from client)<>200 or (select count(*) from "order")<>1000 then
        raise exception 'Нагрузочная повторная генерация не соответствует количеству';
    end if;
end $$;
set constraints all immediate;
\echo '=== H.1. Два коррелированных подзапроса ==='
explain analyze
select c.courier_id,
       (select count(*) from "order" o where o.courier_id=c.courier_id and o.status='доставлен') as cnt,
       (select coalesce(sum(o.commission),0) from "order" o where o.courier_id=c.courier_id and o.status='доставлен') as commission_sum
from courier c;
\echo '=== H.2. Агрегация одним JOIN ==='
explain analyze
select c.courier_id,count(o.order_id) as cnt,coalesce(sum(o.commission),0) as commission_sum
from courier c left join "order" o on o.courier_id=c.courier_id and o.status='доставлен'
group by c.courier_id;
\echo '=== H.3. Вызов get_statistic ==='
explain analyze select * from get_statistic();
rollback;
\echo 'PERFORMANCE_OK: повторная генерация завершена, планы выведены.'
