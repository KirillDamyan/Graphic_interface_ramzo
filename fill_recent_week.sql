-- 7. События работника — ПОЛНАЯ ЦЕПОЧКА для Ивана Петрова (worker_id=1) на маршрутке M.22331
-- за последнюю неделю (5-11 сентября 2025)

-- 1. Авторизация (открытие) - 10 сентября
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 1, '2025-09-10 08:00:00', NULL, 1, 'S.AUTH', 'Авторизация Ивана через сканбокс', 1);

-- Обновляем авторизацию как завершённую (через 10 секунд)
UPDATE worker_events
SET
    event_type_id = 1,
    event_stop_time = '2025-09-10 08:00:10',
    comment = 'Авторизация завершена'
WHERE worker_id = 1 AND barcode_data = 'S.AUTH' AND event_stop_time IS NULL;

-- 2. Начало маршрутки (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 2, '2025-09-10 08:05:00', NULL, 1, 'M.22331', 'Начал маршрутку "Лосины Изабелла"', 1);

-- Сохраняем ID открытой маршрутки для связи
SET @route_event_id = LAST_INSERT_ID();

-- 3. Начало операции 1 (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-09-10 08:10:00', NULL, 1, 'O.22331-211', 'Начал операцию "Пришить карман"', 1);

-- Сохраняем ID открытой операции 1
SET @op1_event_id = LAST_INSERT_ID();

-- Замеры датчика для операции 1 (пока она активна)
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op1_event_id, '2025-09-10 08:10:05', '2025-09-10 08:10:15', 2.500, 2.450, 0.030, FALSE),
(@op1_event_id, '2025-09-10 08:10:15', '2025-09-10 08:10:25', 2.600, 2.550, 0.025, FALSE);

-- Закрытие операции 1 (обновление той же записи)
UPDATE worker_events
SET
    event_type_id = 5,
    event_stop_time = '2025-09-10 08:25:00',
    comment = 'Закончил операцию "Пришить карман"'
WHERE event_id = @op1_event_id;

-- 4. Начало операции 2 (открытие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-09-10 08:30:00', NULL, 1, 'O.22331-212', 'Начал операцию "Обработать низ"', 1);

-- Сохраняем ID открытой операции 2
SET @op2_event_id = LAST_INSERT_ID();

-- Замеры датчика для операции 2
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op2_event_id, '2025-09-10 08:30:05', '2025-09-10 08:30:15', 2.700, 2.650, 0.020, FALSE),
(@op2_event_id, '2025-09-10 08:30:15', '2025-09-10 08:30:25', 2.750, 2.700, 0.015, FALSE),
(@op2_event_id, '2025-09-10 08:30:25', '2025-09-10 08:30:35', 2.680, 2.670, 0.010, FALSE);

-- Закрытие операции 2
UPDATE worker_events
SET
    event_type_id = 5,
    event_stop_time = '2025-09-10 08:45:00',
    comment = 'Закончил операцию "Обработать низ"'
WHERE event_id = @op2_event_id;

-- 5. Закрытие маршрутки (обновление записи, открытой ранее)
UPDATE worker_events
SET
    event_type_id = 4,
    event_stop_time = '2025-09-10 08:50:00',
    comment = 'Закончил маршрутку "Лосины Изабелла"'
WHERE event_id = @route_event_id;

-- 6. Дополнительные события (отошёл, неисправность)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 6, '2025-09-10 09:00:00', NULL, 1, 'S.LEFT', 'Отошёл на перерыв', 1);

-- Закрываем событие "отошёл"
UPDATE worker_events
SET
    event_stop_time = '2025-09-10 09:10:00',
    comment = 'Вернулся с перерыва'
WHERE worker_id = 1 AND barcode_data = 'S.LEFT' AND event_stop_time IS NULL;

-- Сообщение о неисправности (одномоментное событие)
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(2, 7, '2025-09-11 10:00:00', '2025-09-11 10:00:05', 2, 'S.BROKEN', 'Сообщил о неисправности машины Brother VX-200', 2);

-- Добавляем еще данные за другие дни недели для тестирования
-- 7. Данные за 5 сентября
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-09-05 09:00:00', '2025-09-05 09:30:00', 1, 'O.22331-211', 'Операция "Пришить карман" 5 сентября', 1);

SET @op3_event_id = LAST_INSERT_ID();

INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op3_event_id, '2025-09-05 09:05:00', '2025-09-05 09:05:10', 2.800, 2.750, 0.035, FALSE),
(@op3_event_id, '2025-09-05 09:15:00', '2025-09-05 09:15:10', 2.900, 2.850, 0.030, FALSE);

-- 8. Данные за 8 сентября
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id) VALUES
(1, 3, '2025-09-08 10:00:00', '2025-09-08 10:45:00', 1, 'O.22331-212', 'Операция "Обработать низ" 8 сентября', 1);

SET @op4_event_id = LAST_INSERT_ID();

INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation) VALUES
(@op4_event_id, '2025-09-08 10:05:00', '2025-09-08 10:05:10', 3.000, 2.950, 0.040, FALSE),
(@op4_event_id, '2025-09-08 10:20:00', '2025-09-08 10:20:10', 3.100, 3.050, 0.035, FALSE);