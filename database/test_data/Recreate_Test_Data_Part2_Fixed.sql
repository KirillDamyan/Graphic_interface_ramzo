-- =================================================================
-- GENERATSIYA MARSHRUTOK I OPERATSIY BEZ VREMENNYH TABLIT (CHAST 2)
-- =================================================================

USE scanbox_db_v2;

-- =================================================================
-- SHAG 1: NASTROJKA PARAMETROV (NEZAVISIMO OT PART1)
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
-- SHAG 2: GENERATSIYA MARSHRUTOK NAPRYAMUYU V WORKER_EVENTS
-- =================================================================

DELIMITER //
CREATE PROCEDURE GenerateRoutesAndOperations()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_date DATE;
    DECLARE v_worker_id INT;
    DECLARE v_machine_id INT;
    DECLARE v_routes_count INT;
    DECLARE v_route_num INT;
    DECLARE v_current_time DATETIME;
    DECLARE v_route_duration INT;
    DECLARE v_route_id INT;
    DECLARE v_route_code VARCHAR(20);
    DECLARE v_route_start_time DATETIME;
    DECLARE v_route_end_time DATETIME;
    DECLARE v_ops_count INT;
    DECLARE v_op_num INT;
    DECLARE v_op_duration INT;
    DECLARE v_op_id INT;
    DECLARE v_op_code VARCHAR(10);
    DECLARE v_op_start_time DATETIME;
    DECLARE v_available_ops INT;
    
    DECLARE day_cursor CURSOR FOR 
        SELECT work_date, worker_id, machine_id FROM machine_assignments ORDER BY work_date, worker_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    SET v_available_ops = (SELECT COUNT(*) FROM operations);
    
    OPEN day_cursor;
    read_loop: LOOP
        FETCH day_cursor INTO v_date, v_worker_id, v_machine_id;
        IF done THEN
            LEAVE read_loop;
        END IF;
        
        -- Kolichestvo marshrutok (1-3)
        SET v_routes_count = 1 + FLOOR(RAND() * 3);
        SET v_current_time = TIMESTAMP(v_date, TIME('08:15:00')) + INTERVAL (RAND() * 15) MINUTE;
        
        SET v_route_num = 1;
        route_loop: WHILE v_route_num <= v_routes_count DO
            -- Sluchayno vyboraem marshrutku
            SET v_route_id = 1 + FLOOR(RAND() * 8);
            SET v_route_code = (SELECT route_code FROM route_sheets WHERE route_id = v_route_id);
            
            -- Dlitelnost marshrutki 45-120 minut
            SET v_route_duration = 45 + FLOOR(RAND() * 75);
            
            -- Proverim obed (12:00-13:00)
            IF TIME(v_current_time) < TIME('11:30:00') AND TIME(v_current_time + INTERVAL v_route_duration MINUTE) > TIME('12:00:00') THEN
                SET v_current_time = TIMESTAMP(v_date, TIME('13:00:00'));
            END IF;
            
            SET v_route_start_time = v_current_time;
            SET v_route_end_time = v_current_time + INTERVAL v_route_duration MINUTE;
            
            -- Sozdaem marshrutku v worker_events
            INSERT INTO worker_events (
                worker_id, event_type_id, event_start_time, event_stop_time,
                machine_id, barcode_data, comment
            ) VALUES (
                v_worker_id, 4, v_route_start_time, v_route_end_time,
                v_machine_id, CONCAT('M.', v_route_code),
                CONCAT('Marshrutka "', (SELECT route_name FROM route_sheets WHERE route_id = v_route_id), '"')
            );
            
            -- Generiruem operatsii dlya etoy marshrutki
            SET v_ops_count = 2 + FLOOR(RAND() * 3); -- 2-4 operatsii
            SET v_op_start_time = v_route_start_time + INTERVAL (5 + RAND() * 10) MINUTE;
            
            SET v_op_num = 1;
            operation_loop: WHILE v_op_num <= v_ops_count DO
                -- Sluchayno vyboraem operatsiyu
                SET v_op_id = 1 + FLOOR(RAND() * v_available_ops);
                SET v_op_code = (SELECT operation_code FROM operations WHERE operation_id = v_op_id);
                
                -- Dlitelnost operatsii 8-25 minut
                SET v_op_duration = 8 + FLOOR(RAND() * 17);
                
                -- Proverim chto operatsiya ne vykhodit za ramki marshrutki
                IF v_op_start_time + INTERVAL v_op_duration MINUTE > v_route_end_time THEN
                    SET v_op_duration = TIMESTAMPDIFF(MINUTE, v_op_start_time, v_route_end_time) - 2;
                    IF v_op_duration < 5 THEN
                        SET v_op_duration = 5;
                    END IF;
                END IF;
                
                -- Proverim/sozdaem svyaz v operation_link_route
                IF NOT EXISTS (
                    SELECT 1 FROM operation_link_route 
                    WHERE route_id = v_route_id AND operation_id = v_op_id
                ) THEN
                    INSERT INTO operation_link_route (route_id, operation_id) 
                    VALUES (v_route_id, v_op_id);
                END IF;
                
                -- Sozdaem operatsiyu v worker_events
                INSERT INTO worker_events (
                    worker_id, event_type_id, event_start_time, event_stop_time,
                    machine_id, barcode_data, comment, operation_link_route_id
                ) VALUES (
                    v_worker_id, 5, v_op_start_time, v_op_start_time + INTERVAL v_op_duration MINUTE,
                    v_machine_id, CONCAT('O.', v_route_code, '-', v_op_code),
                    CONCAT('Operatsiya "', (SELECT operation_name FROM operations WHERE operation_id = v_op_id), '"'),
                    (SELECT link_id FROM operation_link_route WHERE route_id = v_route_id AND operation_id = v_op_id)
                );
                
                SET v_op_start_time = v_op_start_time + INTERVAL v_op_duration MINUTE + INTERVAL (1 + RAND() * 3) MINUTE;
                SET v_op_num = v_op_num + 1;
                
                -- Proverim chto ne vykhodim za ramki marshrutki
                IF v_op_start_time >= v_route_end_time THEN
                    LEAVE operation_loop;
                END IF;
            END WHILE operation_loop;
            
            SET v_current_time = v_route_end_time + INTERVAL (5 + RAND() * 10) MINUTE;
            SET v_route_num = v_route_num + 1;
        END WHILE route_loop;
        
    END LOOP;
    CLOSE day_cursor;
END //
DELIMITER ;

CALL GenerateRoutesAndOperations();
DROP PROCEDURE GenerateRoutesAndOperations;

SELECT 'Sozdano marshrutok:' as status, COUNT(*) as kolichestvo 
FROM worker_events WHERE event_type_id = 4;

SELECT 'Sozdano operatsiy:' as status, COUNT(*) as kolichestvo 
FROM worker_events WHERE event_type_id = 5;

SELECT 'Sozdano svyazey operation_link_route:' as status, COUNT(*) as kolichestvo 
FROM operation_link_route;

-- =================================================================
-- SHAG 3: DOBAVLENIE DOPOLNITELNYKH SOBYTIY
-- =================================================================

-- Dobavlyaem sobytiya "otoshel" (event_type_id = 6)
INSERT INTO worker_events (
    worker_id, event_type_id, event_start_time, event_stop_time, 
    machine_id, barcode_data, comment
)
SELECT 
    ma.worker_id, 6,
    TIMESTAMP(wd.work_date, TIME('10:30:00')) + INTERVAL (RAND() * 180) MINUTE as event_start_time,
    TIMESTAMP(wd.work_date, TIME('10:45:00')) + INTERVAL (RAND() * 180) MINUTE as event_stop_time,
    ma.machine_id, 'S.LEFT', 'Pereryv na kafe'
FROM work_days wd
JOIN machine_assignments ma ON wd.work_date = ma.work_date
WHERE RAND() < 0.3 -- 30% veroyatnost
ORDER BY wd.work_date, ma.worker_id;

-- Dobavlyaem neispravnosti (event_type_id = 7)
INSERT INTO worker_events (
    worker_id, event_type_id, event_start_time, event_stop_time,
    machine_id, barcode_data, comment
)
SELECT 
    ma.worker_id, 7,
    TIMESTAMP(wd.work_date, TIME('11:00:00')) + INTERVAL (RAND() * 240) MINUTE as event_start_time,
    TIMESTAMP(wd.work_date, TIME('11:05:00')) + INTERVAL (RAND() * 240) MINUTE as event_stop_time,
    ma.machine_id, 'S.BROKEN',
    CASE FLOOR(RAND() * 4) + 1
        WHEN 1 THEN 'Slomalas pedal'
        WHEN 2 THEN 'Nuzhno pomenyat iglu'  
        WHEN 3 THEN 'Konchalas tkan'
        ELSE 'Neizvestnaya problema'
    END
FROM work_days wd
JOIN machine_assignments ma ON wd.work_date = ma.work_date  
WHERE RAND() < 0.15 -- 15% veroyatnost
ORDER BY wd.work_date, ma.worker_id;

SELECT 'Dobavleno dopolnitelnykh sobytiy:' as status, 
       SUM(CASE WHEN event_type_id = 6 THEN 1 ELSE 0 END) as otoshel,
       SUM(CASE WHEN event_type_id = 7 THEN 1 ELSE 0 END) as neispravnost
FROM worker_events WHERE event_type_id IN (6, 7);

-- Ochiem vremennye tablitsy
DROP TEMPORARY TABLE IF EXISTS work_days;
DROP TEMPORARY TABLE IF EXISTS machine_assignments;

SELECT 'PART 2 ZAVERSHEN USPESHNO!' as status;