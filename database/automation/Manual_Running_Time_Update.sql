-- =================================================================
-- RUCHNOY PERESCHOT RUNNING_TIME DLY MASHINY (TEST)
-- =================================================================
-- Skripi dlya ruchnogo zapuska i testirovaniya rascheta vremeni raboty mashin
-- Ispolzuet dannye iz power_sensor_data cherez worker_events

USE scanbox_db_v2;

-- =================================================================
-- SHAG 1: ANALIZ TEKUSHCHEGO SOSTOYANIYA
-- =================================================================

SELECT 'TEKUSHCHEE SOSTOYANIE RUNNING_TIME:' as analiz_header;

SELECT 
    machine_id,
    machine_name,
    running_time as current_running_time_seconds,
    ROUND(running_time / 3600.0, 2) as current_running_time_hours,
    ROUND(running_time / 60.0, 1) as current_running_time_minutes
FROM sewing_machines
ORDER BY machine_id;

-- =================================================================
-- SHAG 2: ANALIZ DANNYKH POWER_SENSOR_DATA
-- =================================================================

SELECT 'ANALIZ POWER_SENSOR_DATA:' as sensor_header;

-- Kolichestvo zapisey po mashinam
SELECT 
    'Kolichestvo zapisey sensorov po mashinam:' as info,
    we.machine_id,
    sm.machine_name,
    COUNT(psd.sensor_id) as sensor_records_count,
    MIN(psd.measure_time_start) as first_measurement,
    MAX(psd.measure_time_stop) as last_measurement
FROM power_sensor_data psd
JOIN worker_events we ON psd.event_id = we.event_id
JOIN sewing_machines sm ON we.machine_id = sm.machine_id
GROUP BY we.machine_id, sm.machine_name
ORDER BY we.machine_id;

-- Primer neskollkikh zapisey dlya proverki
SELECT 
    'Primer zapisey power_sensor_data (pervye 10):' as primer,
    psd.sensor_id,
    psd.event_id,
    we.machine_id,
    sm.machine_name,
    psd.measure_time_start,
    psd.measure_time_stop,
    TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop) as duration_seconds,
    ROUND(TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop) / 60.0, 1) as duration_minutes
FROM power_sensor_data psd
JOIN worker_events we ON psd.event_id = we.event_id
JOIN sewing_machines sm ON we.machine_id = sm.machine_id
ORDER BY psd.measure_time_start
LIMIT 10;

-- =================================================================
-- SHAG 3: RASCHET NOVOGO RUNNING_TIME (BEZ OBNOVLENIYA)
-- =================================================================

SELECT 'RASCHET NOVOGO RUNNING_TIME:' as raschet_header;

-- Raschet dlya kazhdoy mashiny
SELECT 
    'Sravnenie starogo i novogo running_time:' as sravnenie,
    sm.machine_id,
    sm.machine_name,
    sm.running_time as old_running_time_seconds,
    ROUND(sm.running_time / 3600.0, 2) as old_running_time_hours,
    COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) as new_running_time_seconds,
    ROUND(COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) / 3600.0, 2) as new_running_time_hours,
    (COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) - sm.running_time) as difference_seconds,
    ROUND((COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) - sm.running_time) / 3600.0, 2) as difference_hours
FROM sewing_machines sm
LEFT JOIN worker_events we ON sm.machine_id = we.machine_id
LEFT JOIN power_sensor_data psd ON we.event_id = psd.event_id
GROUP BY sm.machine_id, sm.machine_name, sm.running_time
ORDER BY sm.machine_id;

-- =================================================================
-- SHAG 4: DETALNAYA STATISTIKA PO OPERATSIYAM
-- =================================================================

SELECT 'DETALNAYA STATISTIKA PO OPERATSIYAM:' as operatsii_header;

-- Vremya raboty po operatsiyam
SELECT 
    'Vremya raboty po operatsiyam i mashinam:' as po_operatsiyam,
    we.machine_id,
    sm.machine_name,
    we.event_id,
    we.barcode_data as operation_barcode,
    we.comment as operation_name,
    we.event_start_time as operation_start,
    we.event_stop_time as operation_end,
    TIMESTAMPDIFF(SECOND, we.event_start_time, we.event_stop_time) as operation_duration_seconds,
    COUNT(psd.sensor_id) as sensor_measurements,
    COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) as actual_work_time_seconds,
    ROUND(COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0) / 60.0, 1) as actual_work_time_minutes
FROM worker_events we
JOIN sewing_machines sm ON we.machine_id = sm.machine_id
LEFT JOIN power_sensor_data psd ON we.event_id = psd.event_id
WHERE we.event_type_id = 5  -- tolko operatsii
GROUP BY we.event_id, we.machine_id, sm.machine_name, we.barcode_data, we.comment, we.event_start_time, we.event_stop_time
ORDER BY we.machine_id, we.event_start_time
LIMIT 20;

-- =================================================================
-- SHAG 5: OBNOVLENIE RUNNING_TIME (FAKTICHESKOE)
-- =================================================================

SELECT 'GOTOV OBNOVIT RUNNING_TIME? Vypolnyayem obnovlenie...' as obnovlenie_header;

-- Sozdaem rezervnuyu kopiyu
CREATE TEMPORARY TABLE running_time_backup AS
SELECT machine_id, machine_name, running_time as old_running_time
FROM sewing_machines;

-- Obnovlyaem running_time
UPDATE sewing_machines sm
SET running_time = (
    SELECT COALESCE(SUM(
        TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)
    ), 0)
    FROM power_sensor_data psd 
    JOIN worker_events we ON psd.event_id = we.event_id
    WHERE we.machine_id = sm.machine_id
);

SELECT 'Running_time uspeshno obnivlen!' as rezultat;

-- =================================================================
-- SHAG 6: PROVERKA REZULTATA
-- =================================================================

SELECT 'REZULTAT OBNOVLENIYA:' as rezultat_header;

-- Sravnenie do i posle
SELECT 
    'Sravnenie DO i POSLE obnovleniya:' as final_sravnenie,
    rtb.machine_id,
    rtb.machine_name,
    rtb.old_running_time as old_seconds,
    ROUND(rtb.old_running_time / 3600.0, 2) as old_hours,
    sm.running_time as new_seconds,
    ROUND(sm.running_time / 3600.0, 2) as new_hours,
    (sm.running_time - rtb.old_running_time) as change_seconds,
    ROUND((sm.running_time - rtb.old_running_time) / 3600.0, 2) as change_hours
FROM running_time_backup rtb
JOIN sewing_machines sm ON rtb.machine_id = sm.machine_id
ORDER BY rtb.machine_id;

-- Itogovaya statistika
SELECT 
    'ITOGOVAYA STATISTIKA MASHIN:' as final_stats,
    machine_id,
    machine_name,
    running_time as total_seconds,
    ROUND(running_time / 60.0, 0) as total_minutes,
    ROUND(running_time / 3600.0, 2) as total_hours,
    CASE 
        WHEN running_time > 0 THEN 'Mashina rabotala'
        ELSE 'Mashina ne rabotala'
    END as status
FROM sewing_machines
ORDER BY machine_id;

-- Udalyaem rezervnuyu kopiyu
DROP TEMPORARY TABLE running_time_backup;

SELECT 'PERESCHOT RUNNING_TIME ZAVERSHEN USPESHNO!' as final_message;