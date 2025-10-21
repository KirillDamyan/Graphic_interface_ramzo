-- ===========================================
--  Populate v2 DB: fill links, stats, plans
--  (Использовать в БД scanbox_db_v2)
--  Сделать бекап перед выполнением!
-- ===========================================

START TRANSACTION;

-- ========== 0. Подстраховка: создаём базовые причины простоев, если их нет ==========
INSERT INTO downtime_reasons (reason_name, reason_type)
SELECT * FROM (
  SELECT 'Неисправность машины' AS rn, 'machine' AS rt UNION ALL
  SELECT 'Ожидание материала', 'organization' UNION ALL
  SELECT 'Техническое обслуживание', 'other' UNION ALL
  SELECT 'Ошибка оператора', 'operator' UNION ALL
  SELECT 'Неопределено', 'other'
) s
WHERE NOT EXISTS (
  SELECT 1 FROM downtime_reasons dr WHERE dr.reason_name = s.rn
);

-- ========== 1. Создать operation_link_route для всех существующих operation ↔ route (если нет) ==========
-- Некоторые операции в твоих данных уже имеют поле route_id; связываем по ним.
INSERT IGNORE INTO operation_link_route (route_id, operation_id, created_by_worker_id, created_at)
SELECT o.route_id, o.operation_id, NULL, NOW()
FROM operations o
WHERE o.operation_id IS NOT NULL
  -- unique constraint (route_id, operation_id) prevents дубли
  AND NOT EXISTS (
    SELECT 1 FROM operation_link_route lr
    WHERE lr.operation_id = o.operation_id
      AND ((lr.route_id IS NULL AND o.route_id IS NULL) OR (lr.route_id = o.route_id))
  );

-- ========== 2. Обновить worker_events.operation_link_route_id для событий операций (barcode O.*) ==========
-- Логика: ищем operation по operation_code == barcode_data.
-- Затем пытаемся найти соответствующую связку с той же route_id (operations.route_id).
-- Если связка найдена — присваиваем. Если нет — создаём новую связку с route_id = операции.route_id (или NULL).
-- Используем временную таблицу для удобства.

DROP TEMPORARY TABLE IF EXISTS _we_ops_to_update;
CREATE TEMPORARY TABLE _we_ops_to_update AS
SELECT we.event_id,
       we.barcode_data,
       we.worker_id,
       we.event_start_time,
       o.operation_id,
       o.route_id AS op_route_id
FROM worker_events we
LEFT JOIN operations o ON o.operation_code = we.barcode_data
WHERE we.barcode_data IS NOT NULL
  AND we.barcode_data LIKE 'O.%'
  AND we.operation_link_route_id IS NULL;

-- 2.1 Для тех записей, где уже есть соответствующий operation_link_route (op_id + route_id), присвоим link_id
UPDATE worker_events we
JOIN _we_ops_to_update t ON t.event_id = we.event_id
JOIN operation_link_route lr ON lr.operation_id = t.operation_id AND ( (lr.route_id IS NULL AND t.op_route_id IS NULL) OR (lr.route_id = t.op_route_id) )
SET we.operation_link_route_id = lr.link_id
WHERE we.operation_link_route_id IS NULL;

-- 2.2 Для оставшихся — попытаемся найти по контексту "открытой маршрутки" у того же работника:
-- Мы считаем, что маршрутка — это запись в worker_events с barcode_data LIKE 'M.%' и типом START_ROUTE (2) / END_ROUTE (4),
-- и что операция происходит внутри временного окна этой маршрутки (route.event_start_time <= op.event_start_time <= route.event_stop_time).
-- Для каждой op-event пытаемся найти route event (event_type IN (2,4)) у того же worker, и взять route_code из barcode_data.
-- Затем сопоставляем найденный route_code с route_sheets.route_code, и если существуют operation_link_route для (route_id, operation_id) — используем их.
-- Если подходящей связки нет — создаём новую связку с найденным route_id (или с NULL).

-- 2.2.a Попытка найти route event и присвоить существующий lr.link_id
UPDATE worker_events we
JOIN _we_ops_to_update t ON t.event_id = we.event_id
JOIN worker_events route_ev ON route_ev.worker_id = t.worker_id
    AND route_ev.barcode_data LIKE 'M.%'
    AND route_ev.event_start_time <= t.event_start_time
    AND route_ev.event_stop_time >= t.event_start_time
    AND route_ev.event_type_id IN (
        (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.START_ROUTE' LIMIT 1),
        (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_ROUTE' LIMIT 1)
    )
JOIN route_sheets rs ON rs.route_code = route_ev.barcode_data
JOIN operation_link_route lr ON lr.operation_id = t.operation_id AND lr.route_id = rs.route_id
SET we.operation_link_route_id = lr.link_id
WHERE we.operation_link_route_id IS NULL;

-- 2.2.b Для оставшихся создаём новую запись в operation_link_route (если operation_id извест), связываем и присваиваем
-- Если operation_id NULL (операция неизвестна) — ничего не создаём.
DROP TEMPORARY TABLE IF EXISTS _ops_no_link;
CREATE TEMPORARY TABLE _ops_no_link AS
SELECT t.event_id, t.operation_id, t.op_route_id, t.barcode_data, t.worker_id, t.event_start_time
FROM _we_ops_to_update t
LEFT JOIN worker_events we2 ON we2.event_id = t.event_id
WHERE (we2.operation_link_route_id IS NULL OR we2.operation_link_route_id = 0)
  AND t.operation_id IS NOT NULL;

-- For each such row try to find a route via route events (same logic as above) — if found, use that route_id; else use operation.route_id (t.op_route_id)
DROP TEMPORARY TABLE IF EXISTS _ops_no_link_with_route;
CREATE TEMPORARY TABLE _ops_no_link_with_route SELECT n.*, route_ev.event_id AS route_event_id, rs.route_id AS found_route_id
FROM _ops_no_link n
LEFT JOIN worker_events route_ev ON route_ev.worker_id = n.worker_id
    AND route_ev.barcode_data LIKE 'M.%'
    AND route_ev.event_start_time <= n.event_start_time
    AND route_ev.event_stop_time >= n.event_start_time
    AND route_ev.event_type_id IN (
        (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.START_ROUTE' LIMIT 1),
        (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_ROUTE' LIMIT 1)
    )
LEFT JOIN route_sheets rs ON rs.route_code = route_ev.barcode_data;

-- If found_route_id is null, fallback to t.op_route_id
-- Insert new link rows where none exist for (operation_id, route_id)
INSERT INTO operation_link_route (route_id, operation_id, created_by_worker_id, created_at)
SELECT COALESCE(found_route_id, op_route_id) AS route_id_to_use, operation_id, NULL, NOW()
FROM _ops_no_link_with_route n
LEFT JOIN operation_link_route lr ON lr.operation_id = n.operation_id AND ((lr.route_id = COALESCE(n.found_route_id, n.op_route_id)) OR (lr.route_id IS NULL AND COALESCE(n.found_route_id, n.op_route_id) IS NULL))
WHERE n.operation_id IS NOT NULL
  AND (lr.link_id IS NULL);

-- Finally update worker_events with the newly created link_id
UPDATE worker_events we
JOIN _ops_no_link_with_route n ON n.event_id = we.event_id
JOIN operation_link_route lr ON lr.operation_id = n.operation_id AND ((lr.route_id = COALESCE(n.found_route_id, n.op_route_id)) OR (lr.route_id IS NULL AND COALESCE(n.found_route_id, n.op_route_id) IS NULL))
SET we.operation_link_route_id = lr.link_id
WHERE we.operation_link_route_id IS NULL;

-- ========== 3. Заполнить equipment_status по последним событиям машин ==========
-- Определение статуса:
--  - если последнее событие для машины имеет event_type == S.BROKEN -> BROKEN
--  - elif last event_type IN (START_ROUTE, START_OP) -> WORKING
--  - else -> IDLE

-- Ensure there is a row per machine
INSERT IGNORE INTO equipment_status (machine_id, last_event_time, current_status, current_worker_id)
SELECT m.machine_id, NULL, 'IDLE', NULL FROM sewing_machines m
WHERE NOT EXISTS (SELECT 1 FROM equipment_status es WHERE es.machine_id = m.machine_id);

-- Update with last event info
DROP TEMPORARY TABLE IF EXISTS _last_machine_event;
CREATE TEMPORARY TABLE _last_machine_event AS
SELECT we.machine_id, we.worker_id AS last_worker, we.event_type_id, MAX(we.event_start_time) AS last_time
FROM worker_events we
WHERE we.machine_id IS NOT NULL
GROUP BY we.machine_id;

-- mapping event_type to codes
SET @et_broken = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.BROKEN' LIMIT 1);
SET @et_start_route = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.START_ROUTE' LIMIT 1);
SET @et_start_op = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.START_OP' LIMIT 1);

UPDATE equipment_status es
JOIN _last_machine_event lme ON lme.machine_id = es.machine_id
SET es.last_event_time = lme.last_time,
    es.current_worker_id = lme.last_worker,
    es.current_status = CASE
        WHEN lme.event_type_id = @et_broken THEN 'BROKEN'
        WHEN lme.event_type_id IN (@et_start_route, @et_start_op) THEN 'WORKING'
        ELSE 'IDLE'
    END;

-- ========== 4. Заполнить production_plan (только по маршруткам) на основе реальных выполненных маршруток ==========
-- Plan is per date + route_id. We'll compute actual completed routes per date (event_type = END_ROUTE)
-- and synthesize planned_qty such that for some routes planned > actual, for some planned < actual, for some equal.

-- Get actual completed routes per route/date
DROP TEMPORARY TABLE IF EXISTS _actual_routes;
CREATE TEMPORARY TABLE _actual_routes AS
SELECT rs.route_id, DATE(we.event_start_time) AS dt, COUNT(*) AS actual_completed
FROM worker_events we
JOIN route_sheets rs ON we.barcode_data = rs.route_code -- END_ROUTE rows store M.* in barcode_data
WHERE we.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_ROUTE' LIMIT 1)
GROUP BY rs.route_id, DATE(we.event_start_time);

-- Insert synthetic plans: alternate multiplier by parity of route_id to create mixed cases
INSERT INTO production_plan (date, shop_number, route_id, operation_id, planned_qty, planned_time)
SELECT dt AS date,
       rs.shop_number,
       ar.route_id,
       NULL AS operation_id,
       CASE WHEN MOD(ar.route_id,2)=0 THEN GREATEST(1, CEIL(ar.actual_completed * 1.2))   -- route_id even => plan > actual
            WHEN MOD(ar.route_id,3)=0 THEN FLOOR(GREATEST(0, ar.actual_completed * 0.7))     -- divisible by 3 => plan < actual
            ELSE ar.actual_completed                                                   -- else equal
       END AS planned_qty,
       NULL AS planned_time
FROM _actual_routes ar
JOIN route_sheets rs ON rs.route_id = ar.route_id
-- avoid duplicate plans for same date+route
WHERE NOT EXISTS (
  SELECT 1 FROM production_plan pp WHERE pp.date = ar.dt AND pp.route_id = ar.route_id
);

-- For a few routes/dates that have ZERO actual_completed create some plans (to simulate unmet plans)
INSERT IGNORE INTO production_plan (date, shop_number, route_id, operation_id, planned_qty, planned_time)
SELECT DATE(NOW()) AS date, rs.shop_number, rs.route_id, NULL, 5, NULL
FROM route_sheets rs
WHERE rs.route_id IN (1,3) -- pick some route ids for synthetic future plan
  AND NOT EXISTS (
     SELECT 1 FROM production_plan pp WHERE pp.date = DATE(NOW()) AND pp.route_id = rs.route_id
  );

-- ========== 5. Заполнить daily_stats агрегатами по worker/date/machine/route ==========
-- We'll aggregate:
--  - total_operations = count of completed operations (event_type = END_OP)
--  - total_work_time = sum durations for completed ops (hours)
--  - total_downtime = sum durations for events of type LEFT or BROKEN (hours)
--  - efficiency_percent = 100 * work_time / (work_time + downtime)  (if denom > 0)
--  - output_qty = count of completed routes (END_ROUTE)
-- We group by date, worker_id, machine_id, route_id (route_id derived via operation_link_route or via matching M.* when event_type = END_ROUTE)

DROP TEMPORARY TABLE IF EXISTS _we_for_stats;
CREATE TEMPORARY TABLE _we_for_stats AS
SELECT we.event_id,
       we.worker_id,
       DATE(we.event_start_time) AS dt,
       we.machine_id,
       we.event_type_id,
       we.event_start_time,
       we.event_stop_time,
       we.operation_link_route_id,
       lr.route_id
FROM worker_events we
LEFT JOIN operation_link_route lr ON lr.link_id = we.operation_link_route_id;

-- Aggregate per worker/date/machine/route
INSERT INTO daily_stats (date, shop_number, worker_id, machine_id, route_id, total_operations, total_work_time, total_downtime, efficiency_percent, output_qty)
SELECT
  s.dt AS date,
  rs.shop_number,
  s.worker_id,
  s.machine_id,
  s.route_id,
  SUM(CASE WHEN s.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_OP' LIMIT 1) THEN 1 ELSE 0 END) AS total_operations,
  ROUND(SUM(CASE WHEN s.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_OP' LIMIT 1)
                 AND s.event_stop_time IS NOT NULL
            THEN TIMESTAMPDIFF(SECOND, s.event_start_time, s.event_stop_time)/3600.0 ELSE 0 END), 2) AS total_work_time,
  ROUND(SUM(CASE WHEN s.event_type_id IN (
                   (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.LEFT' LIMIT 1),
                   (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.BROKEN' LIMIT 1)
                 )
                 AND s.event_stop_time IS NOT NULL
            THEN TIMESTAMPDIFF(SECOND, s.event_start_time, s.event_stop_time)/3600.0 ELSE 0 END), 2) AS total_downtime,
  0.0 AS efficiency_percent,
  SUM(CASE WHEN s.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_ROUTE' LIMIT 1) THEN 1 ELSE 0 END) AS output_qty
FROM _we_for_stats s
LEFT JOIN route_sheets rs ON rs.route_id = s.route_id
GROUP BY s.dt, s.worker_id, s.machine_id, s.route_id;

-- Update efficiency_percent based on computed fields
UPDATE daily_stats ds
SET ds.efficiency_percent = CASE
    WHEN (ds.total_work_time + ds.total_downtime) > 0
      THEN ROUND(100.0 * ds.total_work_time / (ds.total_work_time + ds.total_downtime), 2)
    ELSE 0.0
END;

-- ========== 6. Дополнительные мелкие исправления ==========
-- Fix obviously wrong running_time values in sewing_machines (например отрицательные) -> set to 0 if negative
UPDATE sewing_machines SET running_time = 0 WHERE running_time IS NULL OR running_time < 0;

-- Ensure indices exist to speed analytical queries (create only if not exists; MySQL doesn't support CREATE INDEX IF NOT EXISTS in old versions,
-- so we try to create and ignore errors)
-- idxs for worker_events already exist for worker/time and event_type; add idx on barcode_data for faster lookups
ALTER TABLE worker_events ADD INDEX idx_barcode_data (barcode_data(50));

-- also ensure indexes on operation_link_route
ALTER TABLE operation_link_route ADD INDEX idx_op_route (operation_id, route_id);

COMMIT;

-- ========== 7. Report (quick checks) ==========
SELECT
  (SELECT COUNT(*) FROM operation_link_route) AS op_link_route_count,
  (SELECT COUNT(*) FROM production_plan) AS production_plan_count,
  (SELECT COUNT(*) FROM daily_stats) AS daily_stats_count,
  (SELECT COUNT(*) FROM equipment_status) AS equipment_status_count;

-- Optional: sample some filled rows for inspection
SELECT * FROM operation_link_route LIMIT 50;
SELECT * FROM production_plan ORDER BY date DESC LIMIT 30;
SELECT * FROM daily_stats ORDER BY date DESC LIMIT 30;
SELECT * FROM equipment_status;
