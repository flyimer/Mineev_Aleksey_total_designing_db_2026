-- FOOD-107. Закрытие выплат за текущий календарный месяц.
set search_path to mineev_food, pg_catalog;
create procedure courier_salary()
language plpgsql security definer set search_path to pg_catalog, pg_temp as $$
declare
    month_start date := date_trunc('month', current_date)::date;
    next_month date := (month_start + interval '1 month')::date;
    pay_year integer := extract(year from month_start);
    pay_month integer := extract(month from month_start);
begin
    -- Сериализуем расчеты и запоминаем список курьеров для этого запуска.
    -- Вставка новых курьеров и параллельный расчет дождутся завершения транзакции.
    lock table mineev_food.courier in share row exclusive mode;

    with deliveries as (
        select courier_id, count(*) as delivery_count, sum(commission) as commission_sum
        from mineev_food."order"
        where status = 'доставлен'
          and delivery_timestamp >= month_start and delivery_timestamp < next_month
        group by courier_id
    ), calculation as (
        select c.courier_id,
               coalesce(p.coefficient_used, c.coefficient) as coefficient_used,
               coalesce(d.commission_sum, 0) as commission_sum,
               case
                   when d.delivery_count > 500 then 0.5
                   when d.delivery_count > 250 then 0.3
                   when d.delivery_count > 150 then 0.2
                   else 0.1
               end as next_coefficient
        from mineev_food.courier c
        left join deliveries d using (courier_id)
        left join mineev_food.courier_pay p
          on p.courier_id = c.courier_id and p.year = pay_year and p.month = pay_month
    ), payments as (
        insert into mineev_food.courier_pay (year, month, courier_id, amount, coefficient_used)
        select pay_year, pay_month, courier_id, round(commission_sum * coefficient_used, 2), coefficient_used
        from calculation
        on conflict (year, month, courier_id) do update
        set amount = excluded.amount
        returning courier_id
    )
    update mineev_food.courier c
    set coefficient = calc.next_coefficient
    from calculation calc join payments p using (courier_id)
    where c.courier_id = calc.courier_id and c.status <> 'уволен'
      and c.coefficient is distinct from calc.next_coefficient;
end $$;
revoke execute on procedure courier_salary() from public;
