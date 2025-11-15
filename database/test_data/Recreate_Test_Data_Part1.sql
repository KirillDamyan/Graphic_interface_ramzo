-- =================================================================
-- PEREOZDANIE TESTOYKH DANNYKH DLY WORKER_EVENTS
-- =================================================================
-- Period: 10.10.2025 - 20.10.2025 (isklyuchaya vyhodnye 11,12,18,19)
-- Rabochie dni: 10, 13, 14, 15, 16, 17, 20 oktyabrya
-- Rabochee vremya: 8:00-17:00 s obedom 12:00-13:00

USE scanbox_db_v2;

-- =================================================================
-- SHAG 1: OCHISTKA I PERSTRUKTURIROVANIE
-- =================================================================

-- Rezervnaya kopiya pered ochistkoy
DROP TABLE IF EXISTS backup_before_recreate;
CREATE TABLE backup_before_recreate AS 
SELECT 'worker_events' as table_name, COUNT(*) as record_count FROM worker_events
UNION ALL
SELECT 'power_sensor_data' as table_name, COUNT(*) as record_count FROM power_sensor_data
UNION ALL
SELECT 'operation_link_route' as table_name, COUNT(*) as record_count FROM operation_link_route;

-- Ochistit glavnye tablitsy
DELETE FROM power_sensor_data;
DELETE FROM worker_events;  
DELETE FROM operation_link_route;

-- Ispravit operations: sozdat unikalnye kody operatsiy
-- Vmesto obrezki - sozdaem novye unikalnye kody 101, 102, 103...
SET @counter = 100;
UPDATE operations 
SET operation_code = (@counter := @counter + 1)
WHERE operation_code LIKE 'O.%-%'
ORDER BY operation_id;

-- Ispravit route_sheets: ubrat prefix "M." ostavit tolko kod marshrutki  
UPDATE route_sheets
SET route_code = SUBSTRING(route_code, 3)
WHERE route_code LIKE 'M.%';

SELECT 'Dannye ochishcheny i perstrukturirovany' as status;

-- Proverit izmeneniya
SELECT 'IZMENENYE KODY OPERATSIJ:' as header, operation_id, operation_name, operation_code FROM operations ORDER BY operation_id LIMIT 10;
SELECT 'IZMENENYE KODY MARSHRUTOK:' as header, route_id, route_name, route_code FROM route_sheets ORDER BY route_id;

-- =================================================================
-- SHAG 2: NASTROJKA PARAMETROV
-- =================================================================

-- Sozdaem vremennye tablitsy dlya generatsii dannykh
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

-- Raspredelenie mashin po dnyam
DROP TEMPORARY TABLE IF EXISTS machine_assignments;
CREATE TEMPORARY TABLE machine_assignments (
    work_date DATE,
    worker_id INT,
    machine_id INT
);

-- 13-17 oktyabrya: standartoe raspredelenie
INSERT INTO machine_assignments VALUES
('2025-10-13', 1, 1), ('2025-10-13', 2, 2), ('2025-10-13', 3, 3),
('2025-10-14', 1, 1), ('2025-10-14', 2, 2), ('2025-10-14', 3, 3),
('2025-10-15', 1, 1), ('2025-10-15', 2, 2), ('2025-10-15', 3, 3),
('2025-10-16', 1, 1), ('2025-10-16', 2, 2), ('2025-10-16', 3, 3),
('2025-10-17', 1, 1), ('2025-10-17', 2, 2), ('2025-10-17', 3, 3),
-- 10 i 20 oktyabrya: smeshchennoe raspredelenie  
('2025-10-10', 2, 1), ('2025-10-10', 3, 2), ('2025-10-10', 1, 3),
('2025-10-20', 2, 1), ('2025-10-20', 3, 2), ('2025-10-20', 1, 3);

SELECT 'Parametry nastroeny' as status;
SELECT * FROM work_days;
SELECT * FROM machine_assignments ORDER BY work_date, worker_id;

-- =================================================================
-- SHAG 3: GENERATSIYA AVTORIZATSIY (NACHALO DNYA)
-- =================================================================

-- Sozdaem avtorizatsii dlya kazhdogo rabochego dnya
-- Sperva tolko event_start_time, event_stop_time budem dobavlyat v kontse dnya

INSERT INTO worker_events (
    worker_id, 
    event_type_id, 
    event_start_time,
    event_stop_time,
    machine_id,
    barcode_data,
    comment
)
SELECT 
    ma.worker_id,
    1 as event_type_id, -- avtorizatsiya
    TIMESTAMP(wd.work_date, TIME('08:00:00')) + INTERVAL (RAND() * 10) MINUTE as event_start_time, -- 8:00-8:10
    NULL as event_stop_time, -- zapolnim v kontse dnya
    ma.machine_id as machine_id,
    CONCAT('W.', CASE ma.worker_id WHEN 1 THEN '1389' WHEN 2 THEN '1390' WHEN 3 THEN '1391' END) as barcode_data,
    CONCAT('Avtorizatsiya na ', wd.day_name) as comment
FROM work_days wd
JOIN machine_assignments ma ON wd.work_date = ma.work_date
ORDER BY wd.work_date, ma.worker_id;

SELECT 'Sozdano avtorizatsiy:' as status, COUNT(*) as kolichestvo FROM worker_events WHERE event_type_id = 1;

-- =================================================================
-- SHAG 4: GENERATSIYA MARSHRUTOK I OPERATSIY
-- =================================================================

-- Dlya kazhdogo rabotnika v kazhdyy den sozdaem 1-3 marshrutki
-- Kazhdaya marshrutka soderzhit 2-4 operatsii

SET @event_id_counter = (SELECT COALESCE(MAX(event_id), 0) FROM worker_events);

-- Generirn marshrutki sluchaynym obrazom
DROP TEMPORARY TABLE IF EXISTS daily_routes;
CREATE TEMPORARY TABLE daily_routes (
    work_date DATE,
    worker_id INT,
    machine_id INT,
    route_number INT,
    route_id INT,
    route_code VARCHAR(20),
    route_start_time DATETIME,
    route_end_time DATETIME
);

-- Funkciya dlya generatsii sluchaynykh marshrutok na den
DELIMITER //
CREATE PROCEDURE GenerateDailyRoutes()
BEGIN
    DECLARE done INT DEFAULT FALSE;
    DECLARE v_date DATE;
    DECLARE v_worker_id INT;
    DECLARE v_machine_id INT;
    DECLARE v_routes_count INT;
    DECLARE v_route_num INT;
    DECLARE v_current_time DATETIME;
    DECLARE v_route_duration INT;
    
    DECLARE day_cursor CURSOR FOR 
        SELECT work_date, worker_id, machine_id FROM machine_assignments ORDER BY work_date, worker_id;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;
    
    OPEN day_cursor;
    read_loop: LOOP
        FETCH day_cursor INTO v_date, v_worker_id, v_machine_id;
        IF done THEN
            LEAVE read_loop;
        END IF;
        
        -- Sluchyane kolichestvo marshrutok (1-3)
        SET v_routes_count = 1 + FLOOR(RAND() * 3);
        SET v_current_time = TIMESTAMP(v_date, TIME('08:15:00')) + INTERVAL (RAND() * 15) MINUTE;
        
        SET v_route_num = 1;
        WHILE v_route_num <= v_routes_count DO
            -- Sluchayno vyboraem marshrutku
            SET @route_id = 1 + FLOOR(RAND() * 8); -- route_id ot 1 do 8
            SET @route_code = (SELECT route_code FROM route_sheets WHERE route_id = @route_id);
            
            -- Dlitelnost marshrutki 45-120 minut
            SET v_route_duration = 45 + FLOOR(RAND() * 75);
            
            -- Proverim chto ne zakhodim na obed (12:00-13:00)
            IF TIME(v_current_time) < TIME('11:30:00') AND TIME(v_current_time + INTERVAL v_route_duration MINUTE) > TIME('12:00:00') THEN
                -- Perenos nachala na posle obeda
                SET v_current_time = TIMESTAMP(v_date, TIME('13:00:00'));
            END IF;
            
            INSERT INTO daily_routes VALUES (
                v_date,
                v_worker_id, 
                v_machine_id,
                v_route_num,
                @route_id,
                @route_code,
                v_current_time,
                v_current_time + INTERVAL v_route_duration MINUTE
            );
            
            SET v_current_time = v_current_time + INTERVAL v_route_duration MINUTE + INTERVAL (5 + RAND() * 10) MINUTE;
            SET v_route_num = v_route_num + 1;
        END WHILE;
        
    END LOOP;
    CLOSE day_cursor;
END //
DELIMITER ;

CALL GenerateDailyRoutes();
DROP PROCEDURE GenerateDailyRoutes;

SELECT 'Sgenerirono marshrutok:' as status, COUNT(*) as kolichestvo FROM daily_routes;
SELECT 'Primer marshrutok:' as primer, * FROM daily_routes ORDER BY work_date, worker_id, route_number LIMIT 10;

-- Prodolzhenie v sleduyushchem skripte...