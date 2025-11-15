-- ==============================================================================
-- АВТОМАТИЗАЦИЯ ОБНОВЛЕНИЯ НАРАБОТКИ ШВЕЙНЫХ МАШИН
-- ==============================================================================
-- Дата создания: 2025-01-XX
-- Описание: Процедура для ежедневного обновления running_time в 21:00
-- ==============================================================================

USE scanbox_db_v2;  -- ИЗМЕНИТЕ НА ВАШУ БД: scanbox_db_v2_1 или другую

-- Включаем автокоммит для отладки
SET autocommit = 1;

-- ==============================================================================
-- 1. СОЗДАНИЕ STORED PROCEDURE ДЛЯ ОБНОВЛЕНИЯ НАРАБОТКИ
-- ==============================================================================

DELIMITER $$

DROP PROCEDURE IF EXISTS UpdateMachineRunningTime$$

CREATE PROCEDURE UpdateMachineRunningTime()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE machine_id_var INT;
    DECLARE last_service_date DATETIME;
    DECLARE total_running_seconds DECIMAL(20,2);
    DECLARE total_running_hours DECIMAL(10,2);
    DECLARE table_exists INT DEFAULT 0;
    
    -- Проверяем какая таблица существует
    SELECT COUNT(*) INTO table_exists
    FROM INFORMATION_SCHEMA.TABLES
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'sewing_machines';
    
    -- Логирование начала процедуры
    INSERT INTO automation_log (log_time, procedure_name, message) 
    VALUES (NOW(), 'UpdateMachineRunningTime', 
            CONCAT('Запуск обновления наработки машин. Используем таблицу: ', 
                   IF(table_exists > 0, 'sewing_machines', 'machines')));
    
    -- Если существует sewing_machines, используем её
    IF table_exists > 0 THEN
        BEGIN
            DECLARE machine_cursor CURSOR FOR 
                SELECT machine_id, COALESCE(last_tech_service, '1970-01-01 00:00:00') 
                FROM sewing_machines;
            
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
            
            OPEN machine_cursor;
            
            machine_loop: LOOP
                FETCH machine_cursor INTO machine_id_var, last_service_date;
                
                IF done THEN
                    LEAVE machine_loop;
                END IF;
                
                -- Вычисляем общее время работы машины с последнего ТО
                SELECT 
                    COALESCE(SUM(
                        TIMESTAMPDIFF(MICROSECOND, psd.measure_time_start, psd.measure_time_stop) / 1000000.0
                    ), 0) INTO total_running_seconds
                FROM power_sensor_data psd
                JOIN worker_events we ON psd.event_id = we.event_id
                WHERE we.machine_id = machine_id_var
                  AND psd.measure_time_start >= last_service_date
                  AND psd.no_operation = 0;
                
                -- Конвертируем секунды в часы
                SET total_running_hours = total_running_seconds / 3600.0;
                
                -- Обновляем наработку машины
                UPDATE sewing_machines
                SET running_time = total_running_hours,
                    last_running_update = NOW()
                WHERE machine_id = machine_id_var;
                
                -- Логируем результат для каждой машины
                INSERT INTO automation_log (log_time, procedure_name, message) 
                VALUES (NOW(), 'UpdateMachineRunningTime', 
                        CONCAT('Машина ID:', machine_id_var, ' - Наработка: ', total_running_hours, ' часов'));
                
            END LOOP;
            
            CLOSE machine_cursor;
        END;
    ELSE
        -- Используем таблицу machines
        BEGIN
            DECLARE machine_cursor2 CURSOR FOR 
                SELECT machine_id, COALESCE(last_tech_service, '1970-01-01 00:00:00') 
                FROM machines;
            
            DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
            
            OPEN machine_cursor2;
            
            machine_loop2: LOOP
                FETCH machine_cursor2 INTO machine_id_var, last_service_date;
                
                IF done THEN
                    LEAVE machine_loop2;
                END IF;
                
                -- Вычисляем общее время работы машины с последнего ТО
                SELECT 
                    COALESCE(SUM(
                        TIMESTAMPDIFF(MICROSECOND, psd.measure_time_start, psd.measure_time_stop) / 1000000.0
                    ), 0) INTO total_running_seconds
                FROM power_sensor_data psd
                JOIN worker_events we ON psd.event_id = we.event_id
                WHERE we.machine_id = machine_id_var
                  AND psd.measure_time_start >= last_service_date
                  AND psd.no_operation = 0;
                
                -- Конвертируем секунды в часы
                SET total_running_hours = total_running_seconds / 3600.0;
                
                -- Обновляем наработку машины
                UPDATE machines
                SET running_time = total_running_hours,
                    last_running_update = NOW()
                WHERE machine_id = machine_id_var;
                
                -- Логируем результат для каждой машины
                INSERT INTO automation_log (log_time, procedure_name, message) 
                VALUES (NOW(), 'UpdateMachineRunningTime', 
                        CONCAT('Машина ID:', machine_id_var, ' - Наработка: ', total_running_hours, ' часов'));
                
            END LOOP;
            
            CLOSE machine_cursor2;
        END;
    END IF;
    
    -- Логирование завершения
    INSERT INTO automation_log (log_time, procedure_name, message) 
    VALUES (NOW(), 'UpdateMachineRunningTime', 'Обновление наработки завершено');
    
END$$

DELIMITER ;

-- ==============================================================================
-- 2. СОЗДАНИЕ ТАБЛИЦЫ ДЛЯ ЛОГИРОВАНИЯ АВТОМАТИЗАЦИИ
-- ==============================================================================

-- Безопасное создание таблицы automation_log
DROP TABLE IF EXISTS automation_log;

CREATE TABLE automation_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    log_time DATETIME NOT NULL,
    procedure_name VARCHAR(100) NOT NULL,
    message TEXT,
    INDEX idx_log_time (log_time),
    INDEX idx_procedure (procedure_name)
) COMMENT='Логи автоматических процедур';

-- ==============================================================================
-- 3. СОЗДАНИЕ EVENT SCHEDULER ДЛЯ ЕЖЕДНЕВНОГО ЗАПУСКА В 21:00
-- ==============================================================================

-- Включаем Event Scheduler (если не включен)
SET GLOBAL event_scheduler = ON;

-- Удаляем существующий event если есть
DROP EVENT IF EXISTS daily_machine_running_time_update;

-- Создаём новый event
CREATE EVENT daily_machine_running_time_update
ON SCHEDULE EVERY 1 DAY 
STARTS (CURDATE() + INTERVAL 1 DAY + INTERVAL 21 HOUR)  -- Завтра в 21:00
DO
  CALL UpdateMachineRunningTime();

-- ==============================================================================
-- 4. ДОБАВЛЕНИЕ КОЛОНКИ ДЛЯ ОТСЛЕЖИВАНИЯ ПОСЛЕДНЕГО ОБНОВЛЕНИЯ
-- ==============================================================================

-- Добавляем колонку для отслеживания когда последний раз обновлялась наработка
-- Проверяем существование колонки и добавляем если нужно
SET @sql = (
    SELECT IF(
        COUNT(*) = 0,
        'ALTER TABLE sewing_machines ADD COLUMN last_running_update DATETIME COMMENT ''Время последнего обновления наработки''',
        'SELECT ''Column last_running_update already exists'' as message'
    )
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'sewing_machines'
      AND COLUMN_NAME = 'last_running_update'
);

PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- Если используете старую схему с таблицей 'machines', раскомментируйте:
/*
SET @sql2 = (
    SELECT IF(
        COUNT(*) = 0,
        'ALTER TABLE machines ADD COLUMN last_running_update DATETIME COMMENT ''Время последнего обновления наработки''',
        'SELECT ''Column last_running_update already exists in machines'' as message'
    )
    FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'machines'
      AND COLUMN_NAME = 'last_running_update'
);

PREPARE stmt2 FROM @sql2;
EXECUTE stmt2;
DEALLOCATE PREPARE stmt2;
*/

-- ==============================================================================
-- 5. РУЧНОЙ ЗАПУСК ДЛЯ ТЕСТИРОВАНИЯ
-- ==============================================================================

-- Тестовый запуск процедуры (раскомментируйте для проверки):
-- CALL UpdateMachineRunningTime();

-- Проверка результатов:
-- SELECT machine_id, machine_name, running_time, last_running_update 
-- FROM sewing_machines ORDER BY machine_id;

-- Проверка логов:
-- SELECT * FROM automation_log ORDER BY log_time DESC LIMIT 10;

-- ==============================================================================
-- 6. ПРОВЕРКА СТАТУСА EVENT SCHEDULER
-- ==============================================================================

-- Проверить, что Event Scheduler включен:
-- SHOW VARIABLES LIKE 'event_scheduler';

-- Проверить, что event создался:
-- SHOW EVENTS LIKE 'daily_machine_running_time_update';

-- ==============================================================================
-- 7. УПРАВЛЕНИЕ EVENT (при необходимости)
-- ==============================================================================

-- Отключить автоматическое обновление:
-- ALTER EVENT daily_machine_running_time_update DISABLE;

-- Включить автоматическое обновление:
-- ALTER EVENT daily_machine_running_time_update ENABLE;

-- Удалить автоматическое обновление:
-- DROP EVENT IF EXISTS daily_machine_running_time_update;

-- ==============================================================================
-- ПРИМЕЧАНИЯ:
-- ==============================================================================
-- 1. Процедура считает время работы машины суммируя все промежутки
--    measure_time_start → measure_time_stop из power_sensor_data
-- 2. Учитываются только записи после последнего техобслуживания (last_tech_service)
-- 3. Игнорируются записи с no_operation = 1 (холостая работа)
-- 4. Результат сохраняется в часах с точностью до сотых (XX.XX)
-- 5. Event запускается каждый день в 21:00
-- 6. Все операции логируются в таблицу automation_log
-- ==============================================================================