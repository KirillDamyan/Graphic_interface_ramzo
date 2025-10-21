-- DROP DATABASE IF EXISTS scanbox_db_new;
-- CREATE DATABASE scanbox_db_new CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- 1. Справочники (без внешних ключей)
INSERT INTO scanbox_db_new.workers (worker_name, worker_code)
SELECT worker_name, worker_code FROM scanbox_db.workers;

INSERT INTO scanbox_db_new.event_types (event_name, special_event_codes)
SELECT event_name, special_event_codes FROM scanbox_db.event_types;

INSERT INTO scanbox_db_new.sewing_machines (machine_name, machine_number, maschine_const, last_tech_service, running_time)
SELECT machine_name, machine_number, maschine_const, last_tech_service, running_time FROM scanbox_db.sewing_machines;

INSERT INTO scanbox_db_new.scanbox (scanbox_name, scanbox_number)
SELECT scanbox_name, scanbox_number FROM scanbox_db.scanbox;

INSERT INTO scanbox_db_new.route_sheets (route_name, route_code)
SELECT route_name, route_code FROM scanbox_db.route_sheets;

INSERT INTO scanbox_db_new.operations (operation_name, route_id, operation_code)
SELECT operation_name, route_id, operation_code FROM scanbox_db.operations;

-- 2. Основные события (FK на workers, machines и т.д.)
INSERT INTO scanbox_db_new.worker_events 
(worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
SELECT worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id
FROM scanbox_db.worker_events;

-- 3. Датчики (FK на worker_events)
INSERT INTO scanbox_db_new.power_sensor_data (
    event_id,
    measure_time_start,
    measure_time_stop,
    current_value,
    current_value_mean,
    current_value_std,
    no_operation
)
SELECT
    CASE event_id
        WHEN 10 THEN 1
        WHEN 11 THEN 2
        WHEN 12 THEN 3
        WHEN 13 THEN 4
        WHEN 14 THEN 5
        WHEN 15 THEN 6
        WHEN 16 THEN 7
        WHEN 17 THEN 8
        WHEN 18 THEN 9
        WHEN 19 THEN 10
        WHEN 20 THEN 11
        WHEN 21 THEN 12
        WHEN 22 THEN 13
        WHEN 23 THEN 14
        WHEN 24 THEN 15
        WHEN 25 THEN 16
        WHEN 26 THEN 17
        WHEN 27 THEN 18
        WHEN 28 THEN 19
        WHEN 29 THEN 20
        WHEN 30 THEN 21
        WHEN 32 THEN 22
        WHEN 33 THEN 23
        WHEN 34 THEN 24
        WHEN 35 THEN 25
        WHEN 36 THEN 26
        WHEN 37 THEN 27
        WHEN 38 THEN 28
        WHEN 40 THEN 29
        WHEN 41 THEN 30
        WHEN 42 THEN 31
        WHEN 43 THEN 32
        WHEN 44 THEN 33
        WHEN 45 THEN 34
        WHEN 47 THEN 35
        WHEN 48 THEN 36
        WHEN 49 THEN 37
        WHEN 50 THEN 38
        WHEN 51 THEN 39
        WHEN 52 THEN 40
        WHEN 53 THEN 41
        WHEN 55 THEN 42
        WHEN 56 THEN 43
        WHEN 57 THEN 44
        WHEN 58 THEN 45
        WHEN 59 THEN 46
        WHEN 60 THEN 47
        WHEN 61 THEN 48
        WHEN 63 THEN 49
        WHEN 64 THEN 50
        WHEN 65 THEN 51
        WHEN 66 THEN 52
        WHEN 67 THEN 53
        WHEN 68 THEN 54
    END AS event_id,
    measure_time_start,
    measure_time_stop,
    current_value,
    current_value_mean,
    current_value_std,
    no_operation
FROM scanbox_db.power_sensor_data;
