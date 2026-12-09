# Установка и восстановление FoodExpress

Команды выполняются из корня проекта с утилитами PostgreSQL 17 и доступным расширением `uuid-ossp`. Для установки из SQL в пустую базу `foodexpress`:

```bash
psql -X -U postgres -d foodexpress -f db/install.sql
```

Для проверки готового архива создайте отдельную базу:

```bash
createdb -U postgres --encoding=UTF8 --template=template0 foodexpress_restore
psql -X -U postgres -d foodexpress_restore -v ON_ERROR_STOP=1 \
    -c 'create schema exts' -c 'create extension "uuid-ossp" with schema exts'
pg_restore -U postgres --single-transaction --no-owner \
    -d foodexpress_restore db/foodexpress_mineev.backup
psql -X -U postgres -d foodexpress_restore -v ON_ERROR_STOP=1 \
    --single-transaction -f db/schema/grants.sql
```

В архиве только схема `mineev_food`. Сохраните ACL при восстановлении, чтобы ограничения `EXECUTE` для `PUBLIC` действовали сразу. `grants.sql` создает `inspector` с паролем из ТЗ при первом запуске. Для существующей роли используются ее текущие учетные данные. Парольный вход проверялся через SCRAM.

Чтобы пересобрать архив, создайте пустую базу `foodexpress_dump`:

```bash
psql -X -U postgres -d foodexpress_dump -v with_inspector=off -f db/install.sql
pg_dump -U postgres -d foodexpress_dump -n mineev_food -Fc --schema-only --no-owner \
    -f db/foodexpress_mineev.backup
```

[Команды проверки](../tests.md) рассчитаны на отдельную тестовую базу: в них есть `erase_test_data()`.
