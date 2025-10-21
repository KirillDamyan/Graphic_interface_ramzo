-- ==========================================
-- МИГРАЦИЯ: Упрощение связей БД
-- ==========================================
-- Дата: 2025-10-19
-- Описание:
--   1. Убрать created_by_worker_id и created_at из operation_link_route
--   2. Убрать route_id из operations (связь через operation_link_route)
--   3. В production_plan давать связь на operation_link_route.link_id вместо route_id и operation_id

USE scanbox_db_v2;

SET FOREIGN_KEY_CHECKS = 0;

-- ==========================================
-- ШАГ 1: Очистка operation_link_route
-- ==========================================
-- Убираем столбцы created_by_worker_id и created_at

-- 1.1 Удаляем внешний ключ на workers
ALTER TABLE operation_link_route 
DROP FOREIGN KEY operation_link_route_ibfk_3;

-- 1.2 Удаляем столбцы
ALTER TABLE operation_link_route 
DROP COLUMN created_by_worker_id,
DROP COLUMN created_at;

-- ==========================================
-- ШАГ 2: Очистка operations
-- ==========================================
-- Убираем route_id (связь теперь только через operation_link_route)

-- 2.1 Удаляем внешний ключ на route_sheets
ALTER TABLE operations 
DROP FOREIGN KEY operations_ibfk_1;

-- 2.2 Удаляем индекс
ALTER TABLE operations 
DROP INDEX idx_route_id;

-- 2.3 Удаляем столбец route_id
ALTER TABLE operations 
DROP COLUMN route_id;

-- ==========================================
-- ШАГ 3: Изменение production_plan
-- ==========================================
-- Заменяем route_id и operation_id на operation_link_route_id

-- 3.1 Создаём временную таблицу для сохранения данных
CREATE TABLE production_plan_temp AS 
SELECT 
    pp.*,
    olr.link_id as operation_link_route_id
FROM production_plan pp
LEFT JOIN operation_link_route olr 
    ON pp.route_id = olr.route_id 
    AND pp.operation_id = olr.operation_id;

-- 3.2 Удаляем внешние ключи старой таблицы
ALTER TABLE production_plan 
DROP FOREIGN KEY production_plan_ibfk_1,
DROP FOREIGN KEY production_plan_ibfk_2;

-- 3.3 Удаляем старые столбцы и индекс
ALTER TABLE production_plan 
DROP INDEX idx_plan_date,
DROP COLUMN route_id,
DROP COLUMN operation_id;

-- 3.4 Добавляем новый столбец operation_link_route_id
ALTER TABLE production_plan 
ADD COLUMN operation_link_route_id INT NULL AFTER shop_number,
ADD INDEX idx_operation_link (operation_link_route_id);

-- 3.5 Добавляем внешний ключ на operation_link_route
ALTER TABLE production_plan 
ADD CONSTRAINT fk_production_plan_operation_link 
    FOREIGN KEY (operation_link_route_id) 
    REFERENCES operation_link_route(link_id) 
    ON DELETE CASCADE;

-- 3.6 Восстанавливаем данные из временной таблицы
UPDATE production_plan pp
INNER JOIN production_plan_temp ppt ON pp.plan_id = ppt.plan_id
SET pp.operation_link_route_id = ppt.operation_link_route_id;

-- 3.7 Удаляем временную таблицу
DROP TABLE production_plan_temp;

-- 3.8 Пересоздаём индекс для date + shop_number
ALTER TABLE production_plan 
ADD INDEX idx_plan_date (date, shop_number);

-- ==========================================
-- ШАГ 4: Обновление комментариев
-- ==========================================

ALTER TABLE operation_link_route 
COMMENT='Связь операций с маршрутками (динамическая)';

ALTER TABLE operations 
COMMENT='Операции (справочник из базы заказчика)';

ALTER TABLE production_plan 
COMMENT='Плановые задания (Plan vs Fact через operation_link_route)';

SET FOREIGN_KEY_CHECKS = 1;

-- ==========================================
-- ПРОВЕРКА РЕЗУЛЬТАТА
-- ==========================================

-- Проверяем структуру таблиц
DESCRIBE operation_link_route;
DESCRIBE operations;
DESCRIBE production_plan;

-- Проверяем количество записей
SELECT 
    'operation_link_route' as table_name, 
    COUNT(*) as row_count 
FROM operation_link_route
UNION ALL
SELECT 
    'operations' as table_name, 
    COUNT(*) as row_count 
FROM operations
UNION ALL
SELECT 
    'production_plan' as table_name, 
    COUNT(*) as row_count 
FROM production_plan;

-- Проверяем внешние ключи
SELECT 
    TABLE_NAME,
    COLUMN_NAME,
    CONSTRAINT_NAME,
    REFERENCED_TABLE_NAME,
    REFERENCED_COLUMN_NAME
FROM information_schema.KEY_COLUMN_USAGE
WHERE TABLE_SCHEMA = 'scanbox_db_v2'
    AND TABLE_NAME IN ('operation_link_route', 'operations', 'production_plan')
    AND REFERENCED_TABLE_NAME IS NOT NULL
ORDER BY TABLE_NAME, ORDINAL_POSITION;

-- ==========================================
-- ГОТОВО!
-- ==========================================
-- Теперь структура БД:
-- 
-- 1. operation_link_route (упрощена):
--    - link_id (PK)
--    - route_id (FK → route_sheets)
--    - operation_id (FK → operations)
--    - UNIQUE (route_id, operation_id)
--
-- 2. operations (упрощена):
--    - operation_id (PK)
--    - operation_name
--    - operation_code (UNIQUE)
--    - norm_time, avg_time, min_time, max_time
--    (без route_id - связь через operation_link_route)
--
-- 3. production_plan (связь через link_id):
--    - plan_id (PK)
--    - date
--    - shop_number
--    - operation_link_route_id (FK → operation_link_route)
--    - planned_qty
--    - planned_time
-- ==========================================
