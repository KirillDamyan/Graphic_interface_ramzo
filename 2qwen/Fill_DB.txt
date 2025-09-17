-- Очистим таблицы перед заполнением (если нужно перезапустить)
SET FOREIGN_KEY_CHECKS = 0;
TRUNCATE TABLE power_sensor_data;
TRUNCATE TABLE worker_events;
TRUNCATE TABLE operations;
TRUNCATE TABLE route_sheets;
TRUNCATE TABLE scanbox;
TRUNCATE TABLE sewing_machines;
TRUNCATE TABLE event_types;
TRUNCATE TABLE workers;
SET FOREIGN_KEY_CHECKS = 1;

-- 1. Работники
INSERT INTO workers (worker_name, worker_code) VALUES
('Иван Петров', 'W.1389'),
('Мария Сидорова', 'W.1390'),
('Алексей Козлов', 'W.1391');

-- 2. Типы событий
INSERT INTO event_types (event_name, special_event_codes) VALUES
('авторизовался', 'S.AUTH'),
('начал маршрутку', 'S.START_ROUTE'),
('начал операцию', 'S.START_OP'),
('закончил маршрутку', 'S.END_ROUTE'),
('закончил операцию', 'S.END_OP'),
('отошёл', 'S.LEFT'),
('сообщил о неисправности оборудования', 'S.BROKEN');

-- 3. Швейные машинки
INSERT INTO sewing_machines (machine_name, machine_number, maschine_const) VALUES
('Panasonic J100', 'MCH-001', 10),
('Brother VX-200', 'MCH-002', 12),
('Juki TL-98Q', 'MCH-003', 8);

-- 4. Сканбоксы
INSERT INTO scanbox (scanbox_name, scanbox_number) VALUES
('Сканбокс-М', 'SBX-001'),
('Сканбокс-ЖК', 'SBX-002');

-- 5. Маршрутные листы
INSERT INTO route_sheets (route_name, route_code) VALUES
('Лосины Изабелла', 'M.22331'),
('Футболка Базик', 'M.22332');

-- 6. Операции (с привязкой к маршруткам и штрихкодами в формате O.маршрутка-операция)
INSERT INTO operations (operation_name, route_id, operation_code) VALUES
('Пришить карман', 1, 'O.22331-211'),      -- маршрутка 22331, операция 211
('Обработать низ', 1, 'O.22331-212'),       -- маршрутка 22331, операция 212
('Пришить воротник', 2, 'O.22332-301');     -- маршрутка 22332, операция 301

-- 7. События работника — ПОЛНАЯ ЦЕПОЧКА для Ивана Петрова (worker_id=1) на маршрутке M.22331

-- 1. Авторизация (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 1, '2025-04-05 08:00:00', NULL, 1, 'S.AUTH', 'Авторизация Ивана через сканбокс', 1);

-- Обновляем авторизацию как завершённую (через 10 секунд)
UPDATE worker_events
SET
    event_type_id = 1,  -- тип остаётся "авторизовался" (если не нужно менять тип)
    event_stop_time = '2025-04-05 08:00:10',
    comment = 'Авторизация завершена'
WHERE worker_id = 1 AND barcode_data = 'S.AUTH' AND event_stop_time IS NULL;

-- 2. Начало маршрутки (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 2, '2025-04-05 08:05:00', NULL, 1, 'M.22331', 'Начал маршрутку "Лосины Изабелла"', 1);

-- Сохраняем ID открытой маршрутки для связи
SET @route_event_id = LAST_INSERT_ID();

-- 3. Начало операции 1 (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-04-05 08:10:00', NULL, 1, 'O.22331-211', 'Начал операцию "Пришить карман"', 1);

-- Сохраняем ID открытой операции 1
SET @op1_event_id = LAST_INSERT_ID();

-- Замеры датчика для операции 1 (пока она активна)
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op1_event_id, '2025-04-05 08:10:05', '2025-04-05 08:10:15', 2.500, 2.450, 0.030, FALSE),
(@op1_event_id, '2025-04-05 08:10:15', '2025-04-05 08:10:25', 2.600, 2.550, 0.025, FALSE);

-- Закрытие операции 1 (обновление той же записи)
UPDATE worker_events
SET
    event_type_id = 5,  -- "закончил операцию"
    event_stop_time = '2025-04-05 08:25:00',
    comment = 'Закончил операцию "Пришить карман"'
WHERE event_id = @op1_event_id;

-- 4. Начало операции 2 (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-04-05 08:30:00', NULL, 1, 'O.22331-212', 'Начал операцию "Обработать низ"', 1);

-- Сохраняем ID открытой операции 2
SET @op2_event_id = LAST_INSERT_ID();

-- Замеры датчика для операции 2
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op2_event_id, '2025-04-05 08:30:05', '2025-04-05 08:30:15', 2.700, 2.650, 0.020, FALSE),
(@op2_event_id, '2025-04-05 08:30:15', '2025-04-05 08:30:25', 2.750, 2.700, 0.015, FALSE),
(@op2_event_id, '2025-04-05 08:30:25', '2025-04-05 08:30:35', 2.680, 2.670, 0.010, FALSE);

-- Закрытие операции 2
UPDATE worker_events
SET
    event_type_id = 5,
    event_stop_time = '2025-04-05 08:45:00',
    comment = 'Закончил операцию "Обработать низ"'
WHERE event_id = @op2_event_id;

-- 5. Закрытие маршрутки (обновление записи, открытой ранее)
UPDATE worker_events
SET
    event_type_id = 4,  -- "закончил маршрутку"
    event_stop_time = '2025-04-05 08:50:00',
    comment = 'Закончил маршрутку "Лосины Изабелла"'
WHERE event_id = @route_event_id;

-- 6. Дополнительные события (отошёл, неисправность) — тоже по принципу открытие/закрытие одной записи
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 6, '2025-04-05 09:00:00', NULL, 1, 'S.LEFT', 'Отошёл на перерыв', 1);

-- Закрываем событие "отошёл"
UPDATE worker_events
SET
    event_stop_time = '2025-04-05 09:10:00',
    comment = 'Вернулся с перерыва'
WHERE worker_id = 1 AND barcode_data = 'S.LEFT' AND event_stop_time IS NULL;

-- Сообщение о неисправности (одномоментное событие — можно не обновлять, если не нужно)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(2, 7, '2025-04-05 10:00:00', '2025-04-05 10:00:05', 2, 'S.BROKEN', 'Сообщил о неисправности машины Brother VX-200', 2);

-- Заполняем тестовыми данными
UPDATE sewing_machines 
SET 
    running_time = 120.5
WHERE machine_id = 1;

UPDATE sewing_machines 
SET 
    running_time = 85.75
WHERE machine_id = 2;

UPDATE sewing_machines 
SET 
    running_time = 210.0
WHERE machine_id = 3;
