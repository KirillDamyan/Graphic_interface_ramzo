-- !!! Кодировка и национальные символы
SET NAMES utf8mb4;
SET character_set_client = utf8mb4;
SET character_set_connection = utf8mb4;
SET character_set_results = utf8mb4;

-- ========== 0. ССоздаем новую БД ==========

DROP DATABASE IF EXISTS scanbox_db_new;
CREATE DATABASE scanbox_db_new CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE scanbox_db_new;

-- ========== 1. Справочники ==========
CREATE TABLE workers (
    worker_id      INT AUTO_INCREMENT PRIMARY KEY,
    worker_name    VARCHAR(255) NOT NULL COMMENT 'ФИО',
    worker_code    VARCHAR(50)  UNIQUE COMMENT 'Код работника',
    INDEX idx_worker_code (worker_code)
) COMMENT='Работники';

CREATE TABLE event_types (
    event_type_id   INT AUTO_INCREMENT PRIMARY KEY,
    event_name      VARCHAR(100) NOT NULL UNIQUE,
    special_event_codes VARCHAR(50) UNIQUE COMMENT 'Служебные штрих-коды'
) COMMENT='Типы событий';

CREATE TABLE sewing_machines (
    machine_id        INT AUTO_INCREMENT PRIMARY KEY,
    machine_name      VARCHAR(255) COMMENT 'Модель',
    machine_number    VARCHAR(255) COMMENT 'Инв. номер',
    maschine_const    INT NOT NULL COMMENT 'Константа датчика',
    last_tech_service DATETIME COMMENT 'Дата ТО',
    running_time      DECIMAL(10,2) COMMENT 'Наработка, ч'
) COMMENT='Швейные машины';

CREATE TABLE scanbox (
    scanbox_id     INT AUTO_INCREMENT PRIMARY KEY,
    scanbox_name   VARCHAR(255) COMMENT 'Название скан-бокса',
    scanbox_number VARCHAR(255) COMMENT 'Инв. номер'
) COMMENT='Скан-боксы';

-- ========== 2. Маршрутные листы (новые поля) ==========
CREATE TABLE route_sheets (
    route_id            INT AUTO_INCREMENT PRIMARY KEY,
    route_name          VARCHAR(255),
    route_code          VARCHAR(50) UNIQUE,
    shop_number         VARCHAR(20) COMMENT 'Цех',
    card_number         VARCHAR(50) COMMENT '№ карты раскроя',
    layout_number       VARCHAR(50) COMMENT '№ раскладки',
    product_code        VARCHAR(50) COMMENT 'Код изделия',
    model_number        VARCHAR(50) COMMENT '№ модели',
    order_number        VARCHAR(50) COMMENT '№ заказа',
    size_attr           VARCHAR(255) COMMENT 'Размерные признаки',
    qty_total           INT COMMENT 'Кол-во изделий в партии',
    unit_numbers        VARCHAR(500) COMMENT 'Номера единиц (через запятую)'
) COMMENT='Маршрутные листы';

-- ========== 3. Операции (новые поля) ==========
CREATE TABLE operations (
    operation_id     INT AUTO_INCREMENT PRIMARY KEY,
    operation_name   VARCHAR(255),
    route_id         INT,
    operation_code   VARCHAR(50) UNIQUE,
    norm_time        DECIMAL(8,2) COMMENT 'Норма времени, мин',
    avg_time         DECIMAL(8,2) COMMENT 'Среднее время, мин',
    min_time         DECIMAL(8,2) COMMENT 'Минимальное время, мин',
    max_time         DECIMAL(8,2) COMMENT 'Максимальное время, мин',
    FOREIGN KEY (route_id) REFERENCES route_sheets(route_id) ON DELETE SET NULL,
    INDEX idx_route_id (route_id),
    INDEX idx_operation_code (operation_code)
) COMMENT='Операции по маршрутке';

-- ========== 4. Рабочие события ==========
CREATE TABLE worker_events (
    event_id        BIGINT AUTO_INCREMENT PRIMARY KEY,
    worker_id       INT NOT NULL,
    event_type_id   INT NOT NULL,
    event_start_time DATETIME NOT NULL,
    event_stop_time  DATETIME,
    machine_id       INT,
    barcode_data     VARCHAR(255),
    comment          TEXT,
    scanbox_id       INT COMMENT 'Скан-бокс',
    FOREIGN KEY (worker_id)  REFERENCES workers(worker_id)        ON DELETE CASCADE,
    FOREIGN KEY (event_type_id) REFERENCES event_types(event_type_id) ON DELETE RESTRICT,
    FOREIGN KEY (machine_id) REFERENCES sewing_machines(machine_id) ON DELETE SET NULL,
    FOREIGN KEY (scanbox_id) REFERENCES scanbox(scanbox_id)       ON DELETE SET NULL,
    INDEX idx_worker_time (worker_id, event_start_time),
    INDEX idx_event_type (event_type_id)
) COMMENT='События работника';

-- ========== 5. Датчик тока ==========
CREATE TABLE scanbox_db_new.power_sensor_data (
    sensor_id            BIGINT AUTO_INCREMENT PRIMARY KEY,
    event_id             BIGINT,
    measure_time_start   DATETIME(3) NOT NULL,
    measure_time_stop    DATETIME(3) NOT NULL,
    current_value        DECIMAL(10,3) NOT NULL,
    current_value_mean   DECIMAL(10,3) NOT NULL,
    current_value_std    DECIMAL(10,3) NOT NULL,
    no_operation         BOOLEAN NULL,
    FOREIGN KEY (event_id) REFERENCES scanbox_db_new.worker_events(event_id) ON DELETE SET NULL,
    INDEX idx_event_id (event_id),
    INDEX idx_measure_time (measure_time_start)
) COMMENT='Данные датчика тока';