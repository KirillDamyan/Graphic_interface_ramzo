USE scanbox_db;

CREATE TABLE workers (
    worker_id INT AUTO_INCREMENT PRIMARY KEY,
    worker_name VARCHAR(255) NOT NULL COMMENT 'Имя работника',
    worker_code VARCHAR(50) UNIQUE COMMENT 'Уникальный код работника',
    INDEX idx_worker_code (worker_code)
) COMMENT='Таблица работников. Связь с событиями через worker_id';

CREATE TABLE event_types (
    event_type_id INT AUTO_INCREMENT PRIMARY KEY,
    event_name VARCHAR(100) NOT NULL UNIQUE COMMENT 'Название события',
    special_event_codes VARCHAR(50) UNIQUE COMMENT 'Специальные штрих-коды для сервисных событий'
) COMMENT='Таблица типов события. Бывает авторизовался, начал маршрутку, начал операцию и т.д.';

CREATE TABLE sewing_machines (
    machine_id INT AUTO_INCREMENT PRIMARY KEY,
    machine_name VARCHAR(255) COMMENT 'Модель машины, например Panasonic J100',
    machine_number VARCHAR(255) COMMENT 'Инвентарный номер цеховой',
    maschine_const INT NOT NULL COMMENT 'Константа для коррекции датчика тока'
) COMMENT='Таблица имен швейных машинок';

CREATE TABLE scanbox (
    scanbox_id INT AUTO_INCREMENT PRIMARY KEY,
    scanbox_name VARCHAR(255) COMMENT 'Название (сканбокс, сканбокс-м и т.д.)',
    scanbox_number VARCHAR(255) COMMENT 'Инвентарный номер на предприятии'
) COMMENT='Таблица сканбоксов';

CREATE TABLE route_sheets (
    route_id INT AUTO_INCREMENT PRIMARY KEY,
    route_name VARCHAR(255),
    route_code VARCHAR(50) UNIQUE
) COMMENT='Маршрутные листы';

CREATE TABLE operations (
    operation_id INT AUTO_INCREMENT PRIMARY KEY,
    operation_name VARCHAR(255),
    route_id INT,
    operation_code VARCHAR(50) UNIQUE,
    FOREIGN KEY (route_id) REFERENCES route_sheets(route_id) ON DELETE SET NULL,
    INDEX idx_route_id (route_id),
    INDEX idx_operation_code (operation_code)
) COMMENT='Операции по маршруткам';

CREATE TABLE worker_events (
    event_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    worker_id INT NOT NULL,
    event_type_id INT NOT NULL,
    event_start_time DATETIME NOT NULL,
    event_stop_time DATETIME,
    machine_id INT,
    barcode_data VARCHAR(255) NULL,
    comment TEXT,

    FOREIGN KEY (worker_id) REFERENCES workers(worker_id) ON DELETE CASCADE,
    FOREIGN KEY (event_type_id) REFERENCES event_types(event_type_id) ON DELETE RESTRICT,
    FOREIGN KEY (machine_id) REFERENCES sewing_machines(machine_id) ON DELETE SET NULL,

    INDEX idx_worker_event_time (worker_id, event_start_time),
    INDEX idx_event_type (event_type_id)
) COMMENT='События работника';

CREATE TABLE power_sensor_data (
    sensor_id BIGINT AUTO_INCREMENT PRIMARY KEY,
    event_id BIGINT NULL,
    measure_time_start DATETIME(3) NOT NULL,
    measure_time_stop DATETIME(3) NOT NULL,
    current_value DECIMAL(10,3) NOT NULL,
    current_value_mean DECIMAL(10,3) NOT NULL,
    current_value_std DECIMAL(10,3) NOT NULL,
    no_operation BOOLEAN NULL,

    FOREIGN KEY (event_id) REFERENCES worker_events(event_id) ON DELETE SET NULL,

    INDEX idx_event_id (event_id),
    INDEX idx_measure_time (measure_time_start)
) COMMENT='Данные датчика тока';

ALTER TABLE worker_events
ADD COLUMN scanbox_id INT NULL COMMENT 'ID сканбокса, с которого было зарегистрировано событие';

ALTER TABLE worker_events
ADD CONSTRAINT fk_worker_events_scanbox
FOREIGN KEY (scanbox_id) REFERENCES scanbox(scanbox_id)
ON DELETE SET NULL;

ALTER TABLE sewing_machines
ADD COLUMN last_tech_service DATETIME NULL COMMENT 'дата последнего техобслуживания';
ALTER TABLE sewing_machines
MODIFY COLUMN running_time DECIMAL(10,2) NULL COMMENT 'наработка в часах с даты последнего техобслуживания';