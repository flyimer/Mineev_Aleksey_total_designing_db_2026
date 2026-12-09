# Обоснование ограничений FoodExpress

Рабочая схема `mineev_food`. Нумерация правил соответствует [бизнес-правилам](../docs/company-rules.md). Физическая модель: [типы](schema/01_types.sql), [таблицы](schema/02_tables.sql), [индексы](schema/03_constraints.sql), [триггеры](schema/04_triggers.sql).

Восемь перечислений заданы по BR-4.3, BR-5.5, BR-6.2, BR-7.7, BR-7.9, BR-8.2 и BR-9.1. Имена и значения см. в [01_types.sql](schema/01_types.sql).

## CHECK-ограничения

`CHECK` с `btrim` отклоняет пустые строки и строки из пробелов. Необязательные значения можно передать как `NULL`.

| Таблица | Имя ограничения | Условие | BR и обоснование |
|---|---|---|---|
| client | client_login_nonempty | btrim(login) <> '' | BR-2.1, BR-11.3 — логин обязателен |
| client | client_password_md5 | password ~ '^[0-9a-fA-F]{32}$' | BR-2.3 — ровно MD5 в hex |
| client | client_phone_nonempty | btrim(phone_number) <> '' | BR-2.1, BR-11.3 — телефон обязателен |
| address | address_street_nonempty | btrim(street) <> '' | BR-3.1, BR-11.3 — улица обязательна |
| address | address_house_nonempty | btrim(house_number) <> '' | BR-3.1, BR-11.3 — номер дома обязателен |
| address | address_unit_nonempty | apartment_office is null or btrim(apartment_office) <> '' | BR-3.2, BR-11.3 — квартира/офис необязательны, но не пустая строка |
| restaurant | restaurant_name_nonempty | btrim(restaurant_name) <> '' | BR-4.1, BR-11.3 — название обязательно |
| restaurant | restaurant_description_nonempty | btrim(description) <> '' | BR-4.1, BR-11.3 — описание обязательно |
| restaurant | restaurant_inn_format | 10 или 12 цифр | BR-4.5 — ИНН организации или ИП |
| restaurant | restaurant_ogrn_format | 13 или 15 цифр | BR-4.5 — ОГРН или ОГРНИП |
| restaurant | restaurant_account_format | 20 цифр | BR-4.5 — расчетный счет |
| restaurant | restaurant_work_time | work_end > work_start | BR-4.4 — закрытие позже открытия |
| restaurant | restaurant_rating_range | rating between 0 and 5 | BR-4.2 — диапазон рейтинга; NULL допускается по BR-9.7 |
| courier | courier_last_name_nonempty, courier_first_name_nonempty | непустые фамилия и имя | BR-6.1, BR-11.3 — части имени хранятся отдельно |
| courier | courier_patronymic_nonempty | btrim(patronymic) <> '' | BR-6.1 — отчество непустое, если есть |
| courier | courier_phone_nonempty | btrim(phone_number) <> '' | BR-6.1, BR-11.3 — телефон обязателен |
| courier | courier_dismissal_status | (status = 'уволен') = (dismissal_date is not null) | BR-6.3, BR-11.3 — уволенный имеет дату, работающий не имеет |
| courier | courier_dismissal_date | dismissal_date >= hire_date | BR-6.3 — увольнение не раньше найма |
| courier | courier_coefficient_range | coefficient between 0.1 and 0.5 | BR-6.4 — допустимый коэффициент |
| courier_pay | courier_pay_year_range | year between 1 and 9999 | BR-10.1, BR-10.3, BR-11.6 — календарный год, совместимый с YYYY-MM |
| courier_pay | courier_pay_month_range | month between 1 and 12 | BR-10.1, BR-10.3 — календарный месяц |
| courier_pay | courier_pay_amount_nonnegative | amount >= 0 and amount <> NaN | BR-10.4 — зарплата неотрицательна |
| courier_pay | courier_pay_coefficient_range | coefficient_used between 0.1 and 0.5 | BR-6.4, BR-10.2 — использованный коэффициент в диапазоне |
| product_category | product_category_name_nonempty | btrim(product_category_name) <> '' | BR-5.7, BR-11.3 — название категории обязательно |
| product | product_name_nonempty | btrim(product_name) <> '' | BR-5.2, BR-11.3 — название обязательно |
| product | product_description_nonempty | btrim(description) <> '' | BR-5.2, BR-11.3 — описание обязательно |
| product | product_photo_nonempty | photo_url is null or btrim(photo_url) <> '' | BR-5.6 — фотография необязательна; нет пустой ссылки |
| product | product_price_range | price between 0 and 99999.99 | BR-5.3, BR-11.6 — неотрицательная розничная цена в рублях в выбранном диапазоне |
| product | product_price_kopecks | price = round(price, 2) | BR-11.6 — цена в целых копейках, проверяется без предварительного округления |
| product | product_rating_range | rating between 0 and 5 | BR-5.4 — допустимый диапазон, NULL по BR-9.7 |
| order | order_description_nonempty | btrim(description) <> '' | BR-7.1–BR-7.16 — комментарий необязателен, при вводе должен быть непустым |
| order | order_amount_nonnegative | order_amount >= 0 and order_amount <> NaN | BR-5.3, BR-7.10 — стоимость блюд неотрицательна |
| order | order_commission_check | commission = round(order_amount * 0.10, 2) | BR-1.4, BR-7.10 — комиссия 10%, округление до копеек |
| order | order_total_check | total_amount = order_amount + commission | BR-1.5, BR-7.10 — полная стоимость |
| order | order_minimum_amount | total_amount >= 1000 | BR-1.8, BR-7.11 — минимальная сумма |
| order | order_finite_timestamps | isfinite(order_timestamp) and isfinite(delivery_timestamp) | BR-7.12, BR-11.9 — календарные даты заказа и доставки, NULL до доставки допустим |
| order | order_delivery_time | delivery_timestamp >= order_timestamp | BR-7.13 — хронология; NULL допускается до завершения |
| order | order_delivery_courier | status not in ('в_доставке', 'доставлен') or courier_id is not null | BR-7.5, BR-7.7 — с начала доставки курьер обязателен |
| order | order_delivered_time | status <> 'доставлен' or delivery_timestamp is not null | BR-7.12 — доставленный заказ имеет время завершения |
| order_structure | order_structure_quantity_positive | quantity > 0 and quantity <> NaN | BR-7.15 — положительное, допускается дробное |
| order_structure | order_structure_price_nonnegative | unit_price >= 0 and unit_price <> NaN | BR-5.3, BR-7.10 — историческая цена позиции неотрицательна |
| payment | payment_amount_nonnegative | amount >= 0 and amount <> NaN | BR-8.4, BR-7.11 — денежная сумма согласуется с заказом |
| review | review_description_nonempty | btrim(description) <> '' | BR-9.3, BR-11.3 — текст обязателен |
| review | review_photo_nonempty | photo_url is null or btrim(photo_url) <> '' | BR-9.3 — фото необязательно, нет пустой ссылки |
| review | review_rating_range | rating between 1 and 5 | BR-9.4 — оценка от 1 до 5 |

## PK и UNIQUE

| Таблица | Ключ / ограничение | BR и обоснование |
|---|---|---|
| client | PK client_id | BR-11.1 — UUID записи |
| address | PK address_id | BR-11.1 — UUID адреса |
| restaurant | PK restaurant_id | BR-11.1 — UUID ресторана |
| courier | PK courier_id | BR-11.1 — UUID курьера |
| product_category | PK product_category_id | BR-5.7, BR-11.1 — UUID категории |
| product | PK product_id | BR-11.1 — UUID блюда |
| order | PK order_id | BR-11.1 — UUID заказа |
| payment | PK payment_id | BR-11.1 — UUID попытки оплаты |
| review | PK review_id | BR-11.1 — UUID отзыва |
| client_address | PK (client_id, address_id) | BR-2.5 — уникальная привязка |
| order_structure | PK (order_id, product_id) | BR-7.16 — одна строка блюда на заказ |
| courier_pay | PK (year, month, courier_id) | BR-10.3 — одна выплата на курьера и месяц |
| client | UNIQUE (login) | BR-2.2 — логин уникален |
| client | UNIQUE (phone_number) | BR-2.2 — телефон уникален |
| address | UNIQUE NULLS NOT DISTINCT (street, house_number, apartment_office) | BR-3.3, BR-3.4 — один физический адрес должен иметь один ID; иначе два ресторана обошли бы UNIQUE address_id через две одинаковые строки. NULL трактуется как отсутствие квартиры, а не произвольное значение |
| restaurant | UNIQUE (address_id) | BR-3.3 — один физический адрес не может принадлежать двум ресторанам |
| order | order_client_pair_unique UNIQUE (order_id, client_id) | BR-9.2 — технический ключ для составного FK автора отзыва; пара уже логически уникальна благодаря PK order_id |
| payment | UNIQUE (transaction_id) | BR-8.3 — внешний ID транзакции уникален |
| payment | payment_one_success UNIQUE INDEX (order_id) WHERE status = 'успех' | BR-8.1 — не более одной успешной попытки на заказ |
| review | review_object_unique UNIQUE (order_id, entity_type, entity_id) | BR-9.5 — не более одного отзыва на объект в заказе |

Адресная уникальность сравнивает компоненты в сохраненном написании.

## FK-ограничения

Все FK используют `NO ACTION`, чтобы сохранять историю (BR-3.5).

| Таблица | Столбцы | → Таблица | BR и обоснование |
|---|---|---|---|
| client_address | client_id | client(client_id) | BR-2.4 — существует клиент привязки |
| client_address | address_id | address(address_id) | BR-2.4 — существует адрес привязки |
| restaurant | address_id | address(address_id) | BR-3.3 — один существующий адрес |
| courier_pay | courier_id | courier(courier_id) | BR-10.1, BR-10.2 — выплата конкретному курьеру |
| product | product_category_id | product_category(product_category_id) | BR-5.1 — одна существующая категория |
| product | restaurant_id | restaurant(restaurant_id) | BR-5.1 — один существующий ресторан |
| order | courier_id | courier(courier_id) | BR-7.5 — курьер заказа |
| order | client_id | client(client_id) | BR-7.1, BR-7.2 — клиент заказа |
| order | address_id | address(address_id) | BR-7.4 — адрес доставки |
| order | restaurant_id | restaurant(restaurant_id) | BR-7.2 — ресторан заказа |
| order | client_id, address_id | client_address(client_id, address_id) | BR-7.4 — адрес принадлежит клиенту |
| order_structure | order_id | order(order_id) | BR-7.14 — позиция существующего заказа |
| order_structure | product_id | product(product_id) | BR-7.14 — позиция существующего блюда |
| payment | order_id | order(order_id) | BR-8.1, BR-8.2 — попытка оплаты заказа |
| review | client_id | client(client_id) | BR-9.2 — существующий автор |
| review | order_id | order(order_id) | BR-9.2 — заказ-основание |
| review | order_id, client_id | order(order_id, client_id) | BR-9.2 — отзыв автора, который оформил заказ |

## NOT NULL

Обязательность полей следует из BR-11.3. Основания для ключей и полей, проверяемых через CHECK, указаны выше.

| Таблица | Столбцы | BR и обоснование |
|---|---|---|
| client | login, password, phone_number | BR-2.1–BR-2.3 — данные регистрации |
| restaurant | status, work_start, work_end, inn, ogrn, bank_account | BR-4.1, BR-4.3–BR-4.5 — статус, график и реквизиты обязательны |
| courier | last_name, first_name, status, hire_date, coefficient | BR-6.1–BR-6.5 — имя, фамилия, состояние сотрудника и коэффициент |
| courier_pay | amount, coefficient_used | BR-10.2, BR-11.6 — сумма обязательна и хранится в `numeric(8,2)` (до 999 999,99 ₽), коэффициент фиксируется за месяц |
| order | order_timestamp, status, pay_status, order_amount, commission, total_amount | BR-7.1, BR-7.6–BR-7.12 — момент заказа, состояния и суммы |
| order_structure | quantity, unit_price | BR-7.10, BR-7.15 — количество и цена для расчета суммы |
| payment | payment_type, amount, transaction_id, transaction_timestamp, status | BR-8.2, BR-8.3 — атрибуты каждой попытки |
| review | entity_id, entity_type, rating, review_timestamp | BR-9.1–BR-9.4 — объект и оценка отзыва |

## NULL (осознанно разрешено)

| Таблица | Столбец | BR и объяснение |
|---|---|---|
| address | apartment_office | BR-3.2 — частный дом или отдельный вход |
| courier | dismissal_date | BR-6.3, BR-11.3 — у работающего отсутствует |
| courier | patronymic | BR-6.1 — у курьера может не быть отчества |
| order | courier_id | BR-7.5, BR-7.7 — может быть еще не назначен при оформлении |
| order | description | BR-7.1–BR-7.16 — покупатель может оформить заказ без комментария |
| order | delivery_timestamp | BR-7.12 — до доставки может отсутствовать |
| product | photo_url | BR-5.6 — фото необязательно |
| review | photo_url | BR-9.3 — фото необязательно |
| restaurant, product | rating | BR-9.7 — нет отзывов, среднее неизвестно |

## Межтабличные правила и триггеры

| Механизм | BR | Гарантия |
|---|---|---|
| order_position_check | BR-7.3, BR-7.10 | Блюдо относится к ресторану заказа; сохраняется цена позиции |
| product_restaurant_guard | BR-7.3 | Нельзя сменой ресторана блюда нарушить историю |
| order_final_check, order_structure_final_check | BR-7.3, BR-7.10, BR-7.14, BR-8.4, BR-8.7, BR-9.2 | При COMMIT у заказа есть позиции, их сумма согласована, ресторан и отзывы валидны, сумма попыток и агрегированный статус согласованы |
| payment_amount_check | BR-8.4 | Сумма каждой попытки равна полной сумме заказа |
| payment_status_change | BR-8.7 | Пересчет pay_status при вставке, изменении и удалении платежей; для переноса попытки обновляются оба заказа |
| review_object_check | BR-9.1, BR-9.2 | Отзыв на фактически заказанный объект своего заказа |
| review_rating_change | BR-9.6, BR-9.7 | Пересчет среднего старого и нового объектов, NULL без отзывов, заказ не имеет агрегата |
| product_rating_check, restaurant_rating_check | BR-9.6, BR-9.7 | Прямая запись рейтинга не может отличаться от среднего по отзывам |

Заголовок и позиции заказа вставляются в одной транзакции. Цена позиции по умолчанию берется из меню и сохраняется для истории. `review.entity_id` проверяется по типу объекта, поскольку может ссылаться на заказ, ресторан или блюдо.

BR-8.1 допускает ровно один успех для оплаченного заказа. Для заказа с ошибкой оплаты или в ожидании по BR-8.7 успешных попыток может быть ноль. Наличие работающего курьера по BR-6.6 обеспечивает генератор.

Выбор типов и зависимости описаны в [логической модели](docs/logical_model.md).
