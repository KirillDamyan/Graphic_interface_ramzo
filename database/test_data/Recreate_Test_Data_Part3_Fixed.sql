-- =================================================================
-- ZAVERSHENIE AVTORIZATSIY I GENERATSIYA POWER_SENSOR_DATA (CHAST 3 FIXED)
-- =================================================================

USE scanbox_db_v2;

-- =================================================================
-- SHAG 1: NASTROJKA PARAMETROV (NEZAVISIMO OT PREDYDUSHCHIKH SKRIPTOV)
-- =================================================================

-- Recreatem work_days i machine_assignments 
DROP TEMPORARY TABLE IF EXISTS work_days;
CREATE TEMPORARY TABLE work_days (
    work_date DATE,
    day_name VARCHAR(20)
);

INSERT INTO work_days VALUES 
('2025-10-10', 'Chetversh'),
('2025-10-13', 'Ponedelnik'), 
('2025-10-14', 'Vtornik'),
('2025-10-15', 'Sreda'),
('2025-10-16', 'Chetverg'),
('2025-10-17', 'Pyatnitsa'),
('2025-10-20', 'Ponedelnik');

DROP TEMPORARY TABLE IF EXISTS machine_assignments;
CREATE TEMPORARY TABLE machine_assignments (
    work_date DATE,
    worker_id INT,
    machine_id INT
);

INSERT INTO machine_assignments VALUES
('2025-10-13', 1, 1), ('2025-10-13', 2, 2), ('2025-10-13', 3, 3),
('2025-10-14', 1, 1), ('2025-10-14', 2, 2), ('2025-10-14', 3, 3),
('2025-10-15', 1, 1), ('2025-10-15', 2, 2), ('2025-10-15', 3, 3),
('2025-10-16', 1, 1), ('2025-10-16', 2, 2), ('2025-10-16', 3, 3),
('2025-10-17', 1, 1), ('2025-10-17', 2, 2), ('2025-10-17', 3, 3),
('2025-10-10', 2, 1), ('2025-10-10', 3, 2), ('2025-10-10', 1, 3),
('2025-10-20', 2, 1), ('2025-10-20', 3, 2), ('2025-10-20', 1, 3);

-- =================================================================
-- SHAG 2: ZAVERSHENIE AVTORIZATSIY (KONETS DNYA)
-- =================================================================

-- Obnovlyaem avtorizatsii - dobavlyaem event_stop_time (ukhod domoy)
UPDATE worker_events we
JOIN (
    SELECT 
        wd.work_date,
        ma.worker_id,
        TIMESTAMP(wd.work_date, TIME('17:00:00')) + INTERVAL (RAND() * 30) MINUTE as end_time
    FROM work_days wd
    JOIN machine_assignments ma ON wd.work_date = ma.work_date
) as end_times ON (
    DATE(we.event_start_time) = end_times.work_date 
    AND we.worker_id = end_times.worker_id
)
SET we.event_stop_time = end_times.end_time,
    we.comment = CONCAT(we.comment, ' -> Ukhod domoy')
WHERE we.event_type_id = 1  -- avtorizatsiya
  AND we.event_stop_time IS NULL;

SELECT 'Obnovleno avtorizatsiy s end_time:' as status, COUNT(*) as kolichestvo 
FROM worker_events WHERE event_type_id = 1 AND event_stop_time IS NOT NULL;

-- =================================================================
-- SHAG 3: GENERATSIYA POWER_SENSOR_DATA
-- =================================================================

-- Dlya kazhdoy operatsii sozdaem 3-7 zapisey v power_sensor_data
DELIMITER //
CREATE PROCEDURE GeneratePowerSensorData()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_event_id BIGINT;
    DECLARE v_op_start DATETIME;
    DECLARE v_op_end DATETIME;
    DECLARE v_sensor_count INT;
    DECLARE v_sensor_num INT;
    DECLARE v_current_time DATETIME;
    DECLARE v_sensor_duration INT;
    DECLARE v_pause_duration INT;
    
    DECLARE ops_cursor CURSOR FOR 
        SELECT event_id, event_start_time, event_stop_time
        FROM worker_events 
        WHERE event_type_id = 5  -- zakonchennye operatsii
        ORDER BY event_start_time;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    OPEN ops_cursor;
    operation_loop: LOOP
        FETCH ops_cursor INTO v_event_id, v_op_start, v_op_end;
        IF done THEN
            LEAVE operation_loop;
        END IF;
        
        -- Kolichestvo "nazhatiy pedali" (3-7)
        SET v_sensor_count = 3 + FLOOR(RAND() * 5);
        SET v_current_time = v_op_start + INTERVAL (10 + RAND() * 30) SECOND;
        
        SET v_sensor_num = 1;
        sensor_loop: WHILE v_sensor_num <= v_sensor_count DO
            -- Dlitelnost kazhdogo "nazhatiya" 15-90 sekund
            SET v_sensor_duration = 15 + FLOOR(RAND() * 75);
            
            -- Pauza mezhdu nazhatiyami 5-45 sekund
            SET v_pause_duration = 5 + FLOOR(RAND() * 40);
            
            -- Proverim chto ne vykhodim za ramki operatsii
            IF v_current_time + INTERVAL v_sensor_duration SECOND > v_op_end THEN
                SET v_sensor_duration = TIMESTAMPDIFF(SECOND, v_current_time, v_op_end) - 5;
                IF v_sensor_duration < 10 THEN
                    SET v_sensor_duration = 10;
                END IF;
            END IF;
            
            -- Sozdaem zapis v power_sensor_data (BEZ sewing_machine_id - tolko event_id!)
            INSERT INTO power_sensor_data (
                event_id,
                measure_time_start,
                measure_time_stop,
                current_value,
                current_value_mean,
                current_value_std
            ) VALUES (
                v_event_id,
                v_current_time,
                v_current_time + INTERVAL v_sensor_duration SECOND,
                ROUND(50 + (RAND() * 150), 3), -- current 50-200 mA
                ROUND(50 + (RAND() * 150), 3), -- mean
                ROUND(5 + (RAND() * 15), 3) -- std 
            );
            
            SET v_current_time = v_current_time + INTERVAL v_sensor_duration SECOND + INTERVAL v_pause_duration SECOND;
            SET v_sensor_num = v_sensor_num + 1;
            
            -- Proverim chto ne vykhodim za ramki operatsii
            IF v_current_time >= v_op_end THEN
                LEAVE sensor_loop;
            END IF;
        END WHILE sensor_loop;
        
    END LOOP operation_loop;
    CLOSE ops_cursor;
END //
DELIMITER ;

CALL GeneratePowerSensorData();
DROP PROCEDURE GeneratePowerSensorData;

SELECT 'Sozdano zapisey v power_sensor_data:' as status, COUNT(*) as kolichestvo FROM power_sensor_data;

-- =================================================================
-- SHAG 4: PERESCHOT RUNNING_TIME DLY MASHIN
-- =================================================================

-- Pereschityvaem running_time na osnove power_sensor_data cherez worker_events
UPDATE sewing_machines sm
SET running_time = (
    SELECT COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0)
    FROM power_sensor_data psd 
    JOIN worker_events we ON psd.event_id = we.event_id
    WHERE we.machine_id = sm.machine_id
);

SELECT 'Obnovlen running_time dlya mashin:' as status,
       machine_id, 
       machine_name,
       running_time as total_seconds,
       ROUND(running_time / 3600.0, 2) as total_hours
FROM sewing_machines 
ORDER BY machine_id;

-- =================================================================
-- SHAG 5: FINAL STATISTICS
-- =================================================================

SELECT 'FINALNAYA STATISTIKA SOZDANNYKH DANNYKH:' as header;

-- Statistika po worker_events
SELECT 
    'WORKER_EVENTS PO TIPAM:' as table_name,
    et.event_name,
    we.event_type_id,
    COUNT(*) as kolichestvo,
    COUNT(CASE WHEN we.event_stop_time IS NOT NULL THEN 1 END) as s_stop_time,
    COUNT(CASE WHEN we.event_stop_time IS NULL THEN 1 END) as bez_stop_time
FROM worker_events we
JOIN event_types et ON we.event_type_id = et.event_type_id
GROUP BY we.event_type_id, et.event_name
ORDER BY we.event_type_id;

-- Statistika po dnyam
SELECT 
    'AKTIVNOST PO DNYAM:' as table_name,
    DATE(event_start_time) as work_date,
    COUNT(*) as total_events,
    COUNT(DISTINCT worker_id) as active_workers,
    SUM(CASE WHEN event_type_id = 4 THEN 1 ELSE 0 END) as marshrutok,
    SUM(CASE WHEN event_type_id = 5 THEN 1 ELSE 0 END) as operatsiy
FROM worker_events
WHERE DATE(event_start_time) BETWEEN '2025-10-10' AND '2025-10-20'
GROUP BY DATE(event_start_time)
ORDER BY work_date;

-- Statistika po rabotnikam
SELECT 
    'AKTIVNOST PO RABOTNIKAM:' as table_name,
    we.worker_id,
    w.worker_name,
    COUNT(*) as total_events,
    SUM(CASE WHEN we.event_type_id = 4 THEN 1 ELSE 0 END) as marshrutok,
    SUM(CASE WHEN we.event_type_id = 5 THEN 1 ELSE 0 END) as operatsiy,
    COUNT(DISTINCT DATE(we.event_start_time)) as rabochikh_dney
FROM worker_events we
JOIN workers w ON we.worker_id = w.worker_id
WHERE DATE(we.event_start_time) BETWEEN '2025-10-10' AND '2025-10-20'
  AND we.event_type_id IN (4, 5)
GROUP BY we.worker_id, w.worker_name
ORDER BY we.worker_id;

-- Detalnaya statistika po mashinam
SELECT 
    'ISPOLZOVANIE MASHIN PO DNYAM:' as table_name,
    DATE(we.event_start_time) as work_date,
    we.machine_id,
    sm.machine_name,
    we.worker_id,
    w.worker_name,
    COUNT(*) as events,
    SUM(CASE WHEN we.event_type_id = 5 THEN 1 ELSE 0 END) as operatsiy
FROM worker_events we
JOIN sewing_machines sm ON we.machine_id = sm.machine_id
JOIN workers w ON we.worker_id = w.worker_id  
WHERE DATE(we.event_start_time) BETWEEN '2025-10-10' AND '2025-10-20'
  AND we.event_type_id IN (4, 5)
GROUP BY DATE(we.event_start_time), we.machine_id, sm.machine_name, we.worker_id, w.worker_name
ORDER BY work_date, we.machine_id;

-- Power sensor statistika cherez JOIN s worker_events
SELECT 
    'POWER_SENSOR_DATA STATISTIKA:' as table_name,
    we.machine_id,
    COUNT(*) as sensor_records,
    ROUND(AVG(psd.current_value), 2) as avg_current,
    ROUND(SUM(TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)) / 3600.0, 2) as total_hours
FROM power_sensor_data psd
JOIN worker_events we ON psd.event_id = we.event_id
GROUP BY we.machine_id
ORDER BY we.machine_id;

-- Ochiem vremennye tablitsy
DROP TEMPORARY TABLE IF EXISTS work_days;
DROP TEMPORARY TABLE IF EXISTS machine_assignments;

SELECT 'GENERATSIYA TESTOYKH DANNYKH ZAVERSHENA USPESHNO!' as final_status;