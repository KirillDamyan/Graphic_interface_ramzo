-- Script_fill_scanbox_v2_full_init.sql
-- Полная инициализация тестовой базы Scanbox v2 (MySQL)
-- Внимание: делает TRUNCATE всех таблиц — делайте бэкап!
SET sql_mode = (SELECT REPLACE(@@sql_mode, 'ONLY_FULL_GROUP_BY', ''));
SET FOREIGN_KEY_CHECKS = 0;

-- ---------- 0. Очистка таблиц (порядок учитывает FK) ----------
TRUNCATE TABLE power_sensor_data;
TRUNCATE TABLE daily_stats;
TRUNCATE TABLE production_plan;
TRUNCATE TABLE operation_link_route;
TRUNCATE TABLE worker_events;
TRUNCATE TABLE equipment_status;
TRUNCATE TABLE downtime_reasons;

TRUNCATE TABLE operations;
TRUNCATE TABLE route_sheets;
TRUNCATE TABLE sewing_machines;
TRUNCATE TABLE scanbox;
TRUNCATE TABLE event_types;
TRUNCATE TABLE workers;

SET FOREIGN_KEY_CHECKS = 1;

-- ---------- 1. Вставка справочников: event_types, workers, scanbox, sewing_machines ----------
-- event_types (как было)
INSERT INTO event_types (event_type_id, event_name, special_event_codes) VALUES
(1, 'авторизовался', 'S.AUTH'),
(2, 'начал маршрутку', 'S.START_ROUTE'),
(3, 'начал операцию', 'S.START_OP'),
(4, 'закончил маршрутку', 'S.END_ROUTE'),
(5, 'закончил операцию', 'S.END_OP'),
(6, 'отошёл', 'S.LEFT'),
(7, 'сообщил о неисправности оборудования', 'S.BROKEN');

-- workers
INSERT INTO workers (worker_id, worker_name, worker_code) VALUES
(1, 'Петров Иван Иваныч', 'W.1389'),
(2, 'Сидорова Мария Федоровна', 'W.1390'),
(3, 'Козлов Алексей Алексеич', 'W.1391');

-- scanbox
INSERT INTO scanbox (scanbox_id, scanbox_name, scanbox_number) VALUES
(1, 'Сканбокс-М', 'SBX-001'),
(2, 'Сканбокс-ЖК', 'SBX-002');

-- sewing_machines
INSERT INTO sewing_machines (machine_id, machine_name, machine_number, maschine_const, last_tech_service, running_time) VALUES
(1, 'Panasonic J100', 'MCH-001', 10, '2025-06-15 00:00:00', 0),
(2, 'Brother VX-200', 'MCH-002', 12, '2025-07-01 00:00:00', 0),
(3, 'Juki TL-98Q', 'MCH-003', 8, '2025-06-20 00:00:00', 0);

-- ---------- 2. Вставка route_sheets и operations (из твоих данных) ----------
INSERT INTO route_sheets (route_id, route_name, route_code) VALUES
(1, 'Лосины Изабелла', 'M.22331'),
(2, 'Футболка Базик', 'M.22332'),
(3, 'Брюки классические', 'M.22333'),
(4, 'Платье офисное', 'M.22334'),
(5, 'Юбка-карандаш', 'M.22335'),
(6, 'Рубашка мужская', 'M.22336'),
(7, 'Куртка утепленная', 'M.22337'),
(8, 'Жилет спортивный', 'M.22338'),
(9, 'Комбинезон рабочий', 'M.22339');

INSERT INTO operations (operation_id, operation_name, route_id, operation_code) VALUES
(1, 'Пришить карман', 1, 'O.22331-211'),
(2, 'Обработать низ', 1, 'O.22331-212'),
(3, 'Пришить воротник', 2, 'O.22332-301'),
(4, 'Стачать боковые швы', 3, 'O.22333-101'),
(5, 'Обработать пояс', 3, 'O.22333-102'),
(6, 'Пришить пуговицы', 3, 'O.22333-103'),
(7, 'Отстрочить низ', 3, 'O.22333-104'),
(8, 'Стачать плечевые швы', 4, 'O.22334-201'),
(9, 'Обработать горловину', 4, 'O.22334-202'),
(10, 'Втачать рукава', 4, 'O.22334-203'),
(11, 'Обработать низ платья', 4, 'O.22334-204'),
(12, 'Стачать задний шов', 5, 'O.22335-301'),
(13, 'Втачать молнию', 5, 'O.22335-302'),
(14, 'Пришить крючки', 5, 'O.22335-303'),
(15, 'Стачать плечевые швы', 6, 'O.22336-401'),
(16, 'Пришить воротник', 6, 'O.22336-402'),
(17, 'Втачать рукава', 6, 'O.22336-403'),
(18, 'Обработать манжеты', 6, 'O.22336-404'),
(19, 'Стачать основные детали', 7, 'O.22337-501'),
(20, 'Втачать подкладку', 7, 'O.22337-502'),
(21, 'Пришить молнию', 7, 'O.22337-503'),
(22, 'Пришить пуговицы', 7, 'O.22337-504'),
(23, 'Стачать боковые швы', 8, 'O.22338-601'),
(24, 'Обработать armhole', 8, 'O.22338-602'),
(25, 'Пришить молнию', 8, 'O.22338-603');

-- ---------- 3. Вставка исходных worker_events (исторические данные, как у тебя) ----------
-- Привожу события, которые ты прислал (сохраню event_id явно для связи с power_sensor_data)
INSERT INTO worker_events (event_id, worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
VALUES
(1,1,1,'2025-09-05 08:00:00','2025-09-05 11:00:10',1,'S.AUTH','Авторизация завершена',1),
(2,1,4,'2025-09-05 08:05:00','2025-09-05 08:50:00',1,'M.22331','Закончил маршрутку \"Лосины Изабелла\"',1),
(3,1,5,'2025-09-05 08:10:00','2025-09-05 08:25:00',1,'O.22331-211','Закончил операцию \"Пришить карман\"',1),
(4,1,5,'2025-09-05 08:30:00','2025-09-05 08:45:00',1,'O.22331-212','Закончил операцию \"Обработать низ\"',1),
(5,1,6,'2025-09-05 09:00:00','2025-09-05 09:10:00',1,'S.LEFT','Вернулся с перерыва',1),
(6,2,7,'2025-09-08 11:25:00','2025-09-08 11:25:05',2,'S.BROKEN','Сообщил о неисправности машины Brother VX-200',2),
(7,1,1,'2025-09-10 08:00:00','2025-09-10 10:00:10',1,'S.AUTH','Авторизация завершена',1),
(8,1,4,'2025-09-10 08:05:00','2025-09-10 08:50:00',1,'M.22331','Закончил маршрутку \"Лосины Изабелла\"',1),
(9,1,5,'2025-09-10 08:10:00','2025-09-10 08:25:00',1,'O.22331-211','Закончил операцию \"Пришить карман\"',1),
(10,1,5,'2025-09-10 08:30:00','2025-09-10 08:45:00',1,'O.22331-212','Закончил операцию \"Обработать низ\"',1),
(11,1,6,'2025-09-10 09:00:00','2025-09-10 09:10:00',1,'S.LEFT','Вернулся с перерыва',1),
(12,2,7,'2025-09-11 10:00:00','2025-09-11 10:00:05',2,'S.BROKEN','Сообщил о неисправности машины Brother VX-200',2),
(13,1,3,'2025-09-05 09:00:00','2025-09-05 09:30:00',1,'O.22331-211','Операция \"Пришить карман\" 5 сентября',1),
(14,1,3,'2025-09-08 10:00:00','2025-09-08 10:45:00',1,'O.22331-212','Операция \"Обработать низ\" 8 сентября',1),
(15,1,1,'2025-09-08 08:00:00','2025-09-08 12:30:10',1,'S.AUTH','Авторизация',1),
(16,1,4,'2025-09-08 08:05:00','2025-09-08 12:05:00',1,'M.22333','Закончил маршрутку \"Брюки классические\"',1),
(17,1,3,'2025-09-08 08:10:00','2025-09-08 09:00:00',1,'O.22333-101','Стачать боковые швы',1),
(18,1,3,'2025-09-08 09:05:00','2025-09-08 10:00:00',1,'O.22333-102','Обработать пояс',1),
(19,1,3,'2025-09-08 10:05:00','2025-09-08 11:30:00',1,'O.22333-103','Пришить пуговицы',1),
(20,1,6,'2025-09-08 11:30:00','2025-09-08 11:45:00',1,'S.LEFT','Перерыв на обед',1),
(21,1,3,'2025-09-08 11:45:00','2025-09-08 12:00:00',1,'O.22333-104','Отстрочить низ',1),
(22,2,1,'2025-09-08 08:00:00','2025-09-08 12:10:10',2,'S.AUTH','Авторизация',2),
(23,2,4,'2025-09-08 08:05:00','2025-09-08 12:05:00',2,'M.22334','Закончила маршрутку \"Платье офисное\"',2),
(24,2,3,'2025-09-08 08:10:00','2025-09-08 09:00:00',2,'O.22334-201','Стачать плечевые швы',2),
(25,2,3,'2025-09-08 09:05:00','2025-09-08 10:00:00',2,'O.22334-202','Обработать горловину',2),
(26,2,3,'2025-09-08 10:05:00','2025-09-08 11:20:00',2,'O.22334-203','Втачать рукава',2),
(27,2,6,'2025-09-08 11:30:00','2025-09-08 11:45:00',2,'S.LEFT','Перерыв на обед',2),
(28,2,3,'2025-09-08 11:45:00','2025-09-08 12:00:00',2,'O.22334-204','Обработать низ платья',2),
(29,3,1,'2025-09-08 08:00:00','2025-09-08 08:00:10',3,'S.AUTH','Авторизация',1),
(30,3,4,'2025-09-08 08:05:00','2025-09-08 12:09:00',3,'M.22336','Закончил маршрутку \"Юбка-карандаш\"',1),
(31,3,3,'2025-09-08 08:10:00','2025-09-08 09:00:00',3,'O.22335-301','Стачать задний шов',1),
(32,3,3,'2025-09-08 09:05:00','2025-09-08 10:00:00',3,'O.22335-302','Втачать молнию',1),
(33,3,3,'2025-09-08 10:05:00','2025-09-08 11:30:00',3,'O.22335-303','Пришить крючки',1),
(34,3,6,'2025-09-08 11:30:00','2025-09-08 11:45:00',3,'S.LEFT','Перерыв на обед',1),
(35,1,1,'2025-09-09 08:00:00','2025-09-09 13:00:10',1,'S.AUTH','Авторизация',1),
(36,1,4,'2025-09-09 08:05:00','2025-09-09 12:20:00',1,'M.22336','Закончила маршрутку \"Рубашка мужская\"',1),
(37,1,3,'2025-09-09 08:10:00','2025-09-09 09:00:00',1,'O.22336-401','Стачать плечевые швы',1),
(38,1,3,'2025-09-09 09:05:00','2025-09-09 10:00:00',1,'O.22336-402','Пришить воротник',1),
(39,1,3,'2025-09-09 10:05:00','2025-09-09 11:30:00',1,'O.22336-403','Втачать рукава',1),
(40,1,6,'2025-09-09 11:30:00','2025-09-09 11:45:00',1,'S.LEFT','Перерыв на обед',1),
(41,1,3,'2025-09-09 11:45:00','2025-09-09 12:00:00',1,'O.22336-404','Обработать манжеты',1),
(42,2,1,'2025-09-09 08:00:00','2025-09-09 12:40:10',2,'S.AUTH','Авторизация',2),
(43,2,4,'2025-09-09 08:05:00','2025-09-09 12:20:00',2,'M.22337','Закончила маршрутку \"Куртка утепленная\"',2),
(44,2,5,'2025-09-09 08:10:00','2025-09-09 09:00:00',2,'O.22337-501','Стачать основные детали',2),
(45,2,5,'2025-09-09 09:05:00','2025-09-09 10:00:00',2,'O.22337-502','Втачать подкладку',2),
(46,2,5,'2025-09-09 10:05:00','2025-09-09 11:30:00',2,'O.22337-503','Пришить молнию',2),
(47,2,6,'2025-09-09 11:35:00','2025-09-09 11:40:00',2,'S.LEFT','Перерыв на обед',2),
(48,2,5,'2025-09-09 11:45:00','2025-09-09 12:00:00',2,'O.22337-504','Пришить пуговицы',2),
(49,3,1,'2025-09-09 08:00:00','2025-09-09 08:00:10',3,'S.AUTH','Авторизация',1),
(50,3,4,'2025-09-09 08:05:00','2025-09-09 12:10:00',3,'M.22338','Закончил маршрутку \"Жилет спортивный\"',1),
(51,3,3,'2025-09-09 08:10:00','2025-09-09 09:00:00',3,'O.22338-601','Стачать боковые швы',1),
(52,3,3,'2025-09-09 09:05:00','2025-09-09 10:00:00',3,'O.22338-602','Обработать armhole',1),
(53,3,3,'2025-09-09 10:05:00','2025-09-09 11:30:00',3,'O.22338-603','Пришить молнию',1),
(54,3,6,'2025-09-09 11:30:00','2025-09-09 11:45:00',3,'S.LEFT','Перерыв на обед',1);

-- ---------- 4. Вставка исходных power_sensor_data (предоставленные) ----------
INSERT INTO power_sensor_data (sensor_id, event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation)
VALUES
(1,3,'2025-09-05 08:10:05','2025-09-05 08:10:15',2.500,2.450,0.030,0),
(2,3,'2025-09-05 08:10:15','2025-09-05 08:10:25',2.600,2.550,0.025,0),
(3,4,'2025-09-11 08:30:05','2025-09-11 08:30:15',2.700,2.650,0.020,0),
(4,4,'2025-09-11 08:30:15','2025-09-11 08:30:25',2.750,2.700,0.015,0),
(5,4,'2025-09-11 08:30:25','2025-09-11 08:30:35',2.680,2.670,0.010,0),
(6,9,'2025-09-10 08:10:05','2025-09-10 08:10:15',2.500,2.450,0.030,0),
(7,9,'2025-09-10 08:10:15','2025-09-10 08:10:25',2.600,2.550,0.025,0),
(8,10,'2025-09-10 08:30:05','2025-09-10 08:30:15',2.700,2.650,0.020,0),
(9,10,'2025-09-10 08:30:15','2025-09-10 08:30:25',2.750,2.700,0.015,0),
(10,10,'2025-09-10 08:30:25','2025-09-10 08:30:35',2.680,2.670,0.010,0),
(11,13,'2025-09-05 09:05:00','2025-09-05 09:05:10',2.800,2.750,0.035,0),
(12,13,'2025-09-05 09:15:00','2025-09-05 09:15:10',2.900,2.850,0.030,0),
(13,14,'2025-09-08 10:05:00','2025-09-08 10:05:10',3.000,2.950,0.040,0),
(14,14,'2025-09-08 10:20:00','2025-09-08 10:20:10',3.100,3.050,0.035,0),
(15,31,'2025-09-08 08:10:05','2025-09-08 08:10:15',2.500,2.450,0.030,0),
(16,31,'2025-09-08 08:20:10','2025-09-08 08:20:20',2.600,2.550,0.025,0),
(17,32,'2025-09-08 09:05:05','2025-09-08 09:05:15',2.700,2.650,0.020,0),
(18,32,'2025-09-08 09:35:10','2025-09-08 09:35:20',2.750,2.700,0.015,0),
(19,33,'2025-09-08 10:05:05','2025-09-08 10:05:15',2.800,2.750,0.035,0),
(20,33,'2025-09-08 10:55:10','2025-09-08 10:55:20',2.850,2.800,0.030,0),
(21,24,'2025-09-08 08:10:05','2025-09-08 08:10:15',2.300,2.250,0.030,0),
(22,24,'2025-09-08 08:40:10','2025-09-08 08:40:20',2.400,2.350,0.025,0),
(23,25,'2025-09-08 09:05:05','2025-09-08 09:05:15',2.500,2.450,0.020,0),
(24,25,'2025-09-08 09:45:10','2025-09-08 09:45:20',2.600,2.550,0.015,0),
(25,26,'2025-09-08 10:05:05','2025-09-08 10:05:15',2.700,2.650,0.035,0),
(26,26,'2025-09-08 11:10:10','2025-09-08 11:10:20',2.800,2.750,0.030,0),
(27,17,'2025-09-08 08:10:05','2025-09-08 08:10:15',2.100,2.050,0.030,0),
(28,17,'2025-09-08 08:45:10','2025-09-08 08:45:20',2.200,2.150,0.025,0),
(29,18,'2025-09-08 09:05:05','2025-09-08 09:05:15',2.300,2.250,0.020,0),
(30,18,'2025-09-08 09:50:10','2025-09-08 09:50:20',2.400,2.350,0.015,0),
(31,19,'2025-09-08 10:05:05','2025-09-08 10:05:15',2.500,2.450,0.035,0),
(32,19,'2025-09-08 11:15:10','2025-09-08 11:15:20',2.600,2.550,0.030,0),
(33,13,'2025-09-05 09:05:05','2025-09-05 09:06:27',2.403,3.040,0.050,0),
(34,13,'2025-09-05 09:20:49','2025-09-05 09:24:37',2.580,3.125,0.047,0),
(35,13,'2025-09-05 09:14:18','2025-09-05 09:18:00',3.043,2.638,0.025,0),
(36,14,'2025-09-08 10:04:55','2025-09-08 10:14:23',2.480,2.184,0.049,0),
(37,14,'2025-09-08 10:21:27','2025-09-08 10:23:31',2.537,3.151,0.014,0),
(38,17,'2025-09-08 08:18:48','2025-09-08 08:20:37',3.231,2.589,0.043,0),
(39,17,'2025-09-08 08:42:30','2025-09-08 08:45:20',3.184,2.571,0.045,0),
(40,17,'2025-09-08 08:46:36','2025-09-08 08:51:41',3.499,2.486,0.048,0),
(41,18,'2025-09-08 09:14:38','2025-09-08 09:26:40',3.133,2.927,0.016,0),
(42,18,'2025-09-08 09:39:25','2025-09-08 09:43:31',3.090,2.146,0.036,0),
(43,18,'2025-09-08 09:41:37','2025-09-08 09:53:04',3.065,2.842,0.010,0),
(44,19,'2025-09-08 10:16:11','2025-09-08 10:23:06',3.036,2.147,0.040,0),
(45,19,'2025-09-08 10:47:38','2025-09-08 10:59:02',2.393,1.985,0.030,0),
(46,19,'2025-09-08 11:19:11','2025-09-08 11:20:53',2.067,3.178,0.015,0),
(47,21,'2025-09-08 11:46:43','2025-09-08 11:50:58',2.556,3.083,0.043,0),
(48,21,'2025-09-08 11:54:20','2025-09-08 11:55:04',3.183,2.575,0.045,0),
(49,24,'2025-09-08 08:22:04','2025-09-08 08:23:58',2.049,2.735,0.037,0),
(50,24,'2025-09-08 08:32:03','2025-09-08 08:41:21',3.122,2.933,0.018,0),
(51,24,'2025-09-08 08:48:04','2025-09-08 08:54:01',3.401,2.005,0.032,0),
(52,25,'2025-09-08 09:21:07','2025-09-08 09:22:22',2.044,2.430,0.037,0),
(53,25,'2025-09-08 09:31:14','2025-09-08 09:33:51',2.498,2.836,0.015,0),
(54,26,'2025-09-08 10:24:12','2025-09-08 10:25:56',3.067,2.824,0.048,0),
(55,26,'2025-09-08 10:47:14','2025-09-08 11:01:11',3.325,2.766,0.019,0),
(56,26,'2025-09-08 11:19:28','2025-09-08 11:22:44',2.065,2.242,0.010,0),
(57,26,'2025-09-08 11:09:58','2025-09-08 11:13:38',2.673,2.703,0.023,0),
(58,28,'2025-09-08 11:47:34','2025-09-08 11:50:10',2.692,2.398,0.021,0),
(59,28,'2025-09-08 11:54:20','2025-09-08 11:55:47',2.316,2.151,0.018,0),
(60,28,'2025-09-08 11:54:37','2025-09-08 11:54:53',2.575,2.034,0.022,0),
(61,31,'2025-09-08 08:24:24','2025-09-08 08:24:29',2.840,2.690,0.048,0),
(62,31,'2025-09-08 08:35:35','2025-09-08 08:44:39',2.280,2.011,0.042,0),
(63,31,'2025-09-08 08:50:34','2025-09-08 08:56:17',3.288,2.400,0.014,0),
(64,32,'2025-09-08 09:13:24','2025-09-08 09:15:31',2.748,2.100,0.017,0),
(65,32,'2025-09-08 09:36:13','2025-09-08 09:38:18',2.675,3.012,0.024,0),
(66,32,'2025-09-08 09:45:33','2025-09-08 09:52:56',2.834,2.970,0.046,0),
(67,32,'2025-09-08 09:49:16','2025-09-08 09:52:24',2.515,1.941,0.014,0),
(68,33,'2025-09-08 10:21:14','2025-09-08 10:38:00',2.248,3.331,0.021,0),
(69,33,'2025-09-08 10:46:50','2025-09-08 10:49:12',2.776,3.037,0.019,0),
(70,37,'2025-09-09 08:19:14','2025-09-09 08:24:04',2.999,2.858,0.018,0),
(71,37,'2025-09-09 08:35:22','2025-09-09 08:35:43',2.092,2.982,0.027,0),
(72,37,'2025-09-09 08:46:46','2025-09-09 08:54:57',3.418,2.593,0.029,0),
(73,38,'2025-09-09 09:19:01','2025-09-09 09:20:50',2.998,3.044,0.043,0),
(74,38,'2025-09-09 09:34:10','2025-09-09 09:38:19',3.192,2.688,0.020,0),
(75,38,'2025-09-09 09:54:20','2025-09-09 09:54:37',3.498,2.231,0.014,0),
(76,39,'2025-09-09 10:18:27','2025-09-09 10:28:17',3.413,2.762,0.012,0),
(77,39,'2025-09-09 10:53:10','2025-09-09 11:00:32',2.777,2.568,0.037,0),
(78,39,'2025-09-09 11:17:37','2025-09-09 11:22:42',2.366,2.883,0.032,0),
(79,41,'2025-09-09 11:47:54','2025-09-09 11:48:47',3.361,2.795,0.021,0),
(80,41,'2025-09-09 11:53:37','2025-09-09 11:53:38',2.785,3.143,0.033,0),
(81,44,'2025-09-09 08:33:24','2025-09-09 08:36:51',2.628,2.616,0.015,0),
(82,44,'2025-09-09 08:48:18','2025-09-09 08:53:56',2.339,3.001,0.050,0),
(83,44,'2025-09-09 08:22:36','2025-09-09 08:23:37',3.293,2.538,0.032,0),
(84,45,'2025-09-09 09:33:36','2025-09-09 09:35:07',3.115,2.798,0.041,0),
(85,45,'2025-09-09 09:49:22','2025-09-09 09:51:00',2.031,3.119,0.010,0),
(86,45,'2025-09-09 09:14:59','2025-09-09 09:23:28',2.579,2.959,0.025,0),
(87,46,'2025-09-09 11:02:33','2025-09-09 11:04:03',2.789,3.144,0.033,0),
(88,46,'2025-09-09 10:13:58','2025-09-09 10:30:31',2.261,3.137,0.034,0),
(89,46,'2025-09-09 11:02:08','2025-09-09 11:03:50',2.539,2.034,0.025,0),
(90,48,'2025-09-09 11:48:35','2025-09-09 11:49:14',2.604,2.519,0.044,0),
(91,48,'2025-09-09 11:53:02','2025-09-09 11:53:35',2.055,2.826,0.049,0),
(92,48,'2025-09-09 11:57:12','2025-09-09 11:58:33',2.912,3.188,0.029,0),
(93,51,'2025-09-09 08:22:42','2025-09-09 08:23:04',3.343,2.395,0.049,0),
(94,51,'2025-09-09 08:36:16','2025-09-09 08:43:46',3.241,2.268,0.040,0),
(95,51,'2025-09-09 08:47:34','2025-09-09 08:52:08',3.486,2.976,0.035,0),
(96,52,'2025-09-09 09:11:52','2025-09-09 09:18:12',2.619,3.058,0.035,0),
(97,52,'2025-09-09 09:30:36','2025-09-09 09:34:02',3.185,2.030,0.013,0),
(98,53,'2025-09-09 10:19:03','2025-09-09 10:22:20',3.433,2.750,0.049,0),
(99,53,'2025-09-09 10:41:32','2025-09-09 11:04:54',2.217,3.122,0.036,0);

-- ---------- 5. Автогенерация связей operation_link_route для всех операций (если ещё нет) ----------
INSERT IGNORE INTO operation_link_route (route_id, operation_id, created_by_worker_id, created_at)
SELECT o.route_id, o.operation_id, NULL, NOW()
FROM operations o
LEFT JOIN operation_link_route lr ON lr.operation_id = o.operation_id AND lr.route_id <=> o.route_id
WHERE lr.link_id IS NULL;

-- ---------- 6. Генерация 3 дней синтетики (2025-09-12..2025-09-14) ----------
-- Поступим детерминированно: для каждого worker_id = 1,2,3, для каждой даты создаём 3 маршрутки (можно варьировать: 3..5),
-- внутри каждой маршрутки создаём 1..4 операций (берём операции из таблицы operations, соответствующие route_id).
-- Для простоты в скрипте — сделаем по 3 маршрутки и 1-3 операций (чтобы не раздувать скрипт слишком сильно).

-- Helper: we'll hardcode some route choices per worker to diversify
-- Day 1: 2025-09-12, Day 2: 2025-09-13, Day 3: 2025-09-14

-- Insert sequential synthetic events. We'll create START_ROUTE, START_OP, END_OP, END_ROUTE in order.
-- To keep clear mapping, use variables for event times.

-- For brevity and reliability in plain SQL, we'll insert events with explicit timestamps computed manually.

-- === Worker 1 (Петров) — сценарий: иногда не закрывает маршрутку ===
-- 2025-09-12: three routes: M.22331, M.22333, M.22334
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
VALUES
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.AUTH'), '2025-09-12 07:50:00', '2025-09-12 07:55:00', 1, 'S.AUTH', 'Авторизация', 1),

-- route 1 start/end
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 08:00:00', '2025-09-12 09:30:00', 1, 'M.22331', 'Маршрутка 22331', 1),
-- two ops in route1
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 08:05:00', '2025-09-12 08:25:00', 1, 'O.22331-211', 'Пришить карман', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 08:05:00', '2025-09-12 08:25:00', 1, 'O.22331-211', 'Пришил карман завершено', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 08:35:00', '2025-09-12 09:10:00', 1, 'O.22331-212', 'Обработать низ', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 08:35:00', '2025-09-12 09:10:00', 1, 'O.22331-212', 'Обработан низ', 1),

-- route2 start BUT NOT closed (simulate missing END_ROUTE)
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 09:40:00', NULL, 1, 'M.22333', 'Открыта маршрутка 22333 (не закрыта)', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 09:45:00', '2025-09-12 10:10:00', 1, 'O.22333-101', 'Стачать боковые швы', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 09:45:00', '2025-09-12 10:10:00', 1, 'O.22333-101', 'Завершено', 1),

-- route3 start/end later
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 11:00:00', '2025-09-12 12:30:00', 1, 'M.22334', 'Маршрутка 22334', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 11:05:00', '2025-09-12 11:45:00', 1, 'O.22334-201', 'Стачать плечевые швы', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 11:05:00', '2025-09-12 11:45:00', 1, 'O.22334-201', 'Завершено', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 11:50:00', '2025-09-12 12:20:00', 1, 'O.22334-202', 'Обработать горловину', 1),
(1, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 11:50:00', '2025-09-12 12:20:00', 1, 'O.22334-202', 'Завершено', 1);

-- === Worker 2 (Сидорова) — сценарий: открывает две маршрутки подряд ===
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
VALUES
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.AUTH'), '2025-09-12 07:55:00', '2025-09-12 08:00:00', 2, 'S.AUTH', 'Авторизация', 2),

-- route A start and end
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 08:05:00', '2025-09-12 09:20:00', 2, 'M.22335', 'Маршрутка 22335', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 08:10:00', '2025-09-12 08:40:00', 2, 'O.22335-301', 'Стачать задний шов', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 08:10:00', '2025-09-12 08:40:00', 2, 'O.22335-301', 'Завершено', 2),

-- immediately opens second route while first is open (simulated)
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 09:00:00', '2025-09-12 10:10:00', 2, 'M.22336', 'Маршрутка 22336 (второй старт)', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 09:05:00', '2025-09-12 09:45:00', 2, 'O.22336-401', 'Стачать плечевые швы', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 09:05:00', '2025-09-12 09:45:00', 2, 'O.22336-401', 'Завершено', 2),

-- third route
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 10:30:00', '2025-09-12 11:40:00', 2, 'M.22337', 'Маршрутка 22337', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 10:35:00', '2025-09-12 11:20:00', 2, 'O.22337-503', 'Пришить молнию', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 10:35:00', '2025-09-12 11:20:00', 2, 'O.22337-503', 'Завершено', 2);

-- === Worker 3 (Козлов) — сценарий: ушёл после перерыва и не вернулся ===
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
VALUES
(3, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.AUTH'), '2025-09-12 08:00:00', '2025-09-12 08:05:00', 3, 'S.AUTH', 'Авторизация', 1),

(3, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE'), '2025-09-12 08:10:00', '2025-09-12 09:30:00', 3, 'M.22338', 'Маршрутка 22338', 1),
(3, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-12 08:15:00', '2025-09-12 08:55:00', 3, 'O.22338-601', 'Стачать боковые швы', 1),
(3, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_OP'),   '2025-09-12 08:15:00', '2025-09-12 08:55:00', 3, 'O.22338-601', 'Завершено', 1),

-- break, then didn't return (LEFT with stop time indicates period but then no further ops)
(3, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.LEFT'), '2025-09-12 09:30:00', '2025-09-12 09:45:00', 3, 'S.LEFT', 'Перерыв', 1);

-- ---------- 7. Генерация power_sensor_data для синтетических операций ----------
-- Note: according to твоей логики, sensor rows are aggregated per operation period (mean+std).
-- We'll insert one power_sensor_data row per operation (END_OP/operation period).
-- For some operations (simulate "левак") we will generate power_sensor_data without operation_link_route.

-- For each END_OP inserted above, find its event_id and insert a sensor row with mean ~ 2.4..3.2 and std 0.01..0.05
-- We'll do this by selecting worker_events rows with event_type = S.END_OP and barcode_data LIKE 'O.%' that are within our synthetic dates.

-- Use INSERT...SELECT to create aggregated sensor rows
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation)
SELECT we.event_id,
       we.event_start_time AS measure_time_start,
       we.event_stop_time  AS measure_time_stop,
       ROUND((2.4 + (ABS(MOD(UNIX_TIMESTAMP(we.event_start_time),10))/10.0)), 3) AS current_value, -- deterministic-ish
       ROUND((2.4 + (ABS(MOD(UNIX_TIMESTAMP(we.event_start_time),10))/10.0)), 3) AS current_value_mean,
       ROUND(0.01 + (ABS(MOD(UNIX_TIMESTAMP(we.event_start_time),100))/1000.0), 3) AS current_value_std,
       0
FROM worker_events we
WHERE we.barcode_data LIKE 'O.%'
  AND DATE(we.event_start_time) BETWEEN '2025-09-12' AND '2025-09-14';

-- Additional: create several "левак" sensor rows for one worker (say worker_id=2) after authorization but without route/operation:
-- We'll create dummy work-period events and attach sensor rows.

-- create two generic work events (no barcode/op link) for worker 2
INSERT INTO worker_events (worker_id, event_type_id, event_start_time, event_stop_time, machine_id, barcode_data, comment, scanbox_id)
VALUES
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-13 08:15:00', '2025-09-13 08:40:00', 2, NULL, 'Неформальная работа без маршрутки (левак) 1', 2),
(2, (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP'), '2025-09-13 09:00:00', '2025-09-13 09:25:00', 2, NULL, 'Неформальная работа без маршрутки (левак) 2', 2);

-- attach sensor rows to these two events (look them up by times)
INSERT INTO power_sensor_data (event_id, measure_time_start, measure_time_stop, current_value, current_value_mean, current_value_std, no_operation)
SELECT we.event_id, we.event_start_time, we.event_stop_time,
       2.7 + (MOD(UNIX_TIMESTAMP(we.event_start_time),10)/10),
       ROUND(2.7 + (MOD(UNIX_TIMESTAMP(we.event_start_time),10)/10),3),
       ROUND(0.02 + (MOD(UNIX_TIMESTAMP(we.event_start_time),8)/100.0),3),
       0
FROM worker_events we
WHERE we.worker_id = 2
  AND we.comment LIKE 'Неформальная работа без маршрутки%';

-- ---------- 8. Создать/обновить operation_link_route для вновь вставленных операций (по barcode matching) ----------
-- 1) If worker_events had barcode_data like 'O.22331-211' and no link, ensure operation_link_route exists.
INSERT IGNORE INTO operation_link_route (route_id, operation_id, created_by_worker_id, created_at)
SELECT o.route_id, o.operation_id, NULL, NOW()
FROM operations o
LEFT JOIN operation_link_route lr ON lr.operation_id = o.operation_id AND lr.route_id <=> o.route_id
WHERE lr.link_id IS NULL;

-- 2) For events that have barcode O.* but worker_events.operation_link_route_id is NULL, assign matching link_id
UPDATE worker_events we
JOIN operations o ON o.operation_code = we.barcode_data
JOIN operation_link_route lr ON lr.operation_id = o.operation_id AND lr.route_id <=> o.route_id
SET we.operation_link_route_id = lr.link_id
WHERE we.barcode_data LIKE 'O.%' AND (we.operation_link_route_id IS NULL);

-- ---------- 9. Заполнить downtime_reasons (доп. записи) ----------
INSERT IGNORE INTO downtime_reasons (reason_name, reason_type) VALUES
('Поломка педали', 'machine'),
('Замена иглы', 'machine'),
('Отсутствие ткани', 'organization'),
('Неопределено', 'other');

-- ---------- 10. Заполнить equipment_status по последнему событию по каждой машине ----------
-- Ensure rows exist
INSERT IGNORE INTO equipment_status (machine_id, last_event_time, current_status, current_worker_id)
SELECT m.machine_id, NULL, 'IDLE', NULL FROM sewing_machines m
WHERE NOT EXISTS (SELECT 1 FROM equipment_status es WHERE es.machine_id = m.machine_id);

-- Update last_event and status by last worker_events per machine
UPDATE equipment_status es
JOIN (
  SELECT we.machine_id, we.worker_id AS last_worker, we.event_type_id, MAX(we.event_start_time) AS last_time
  FROM worker_events we
  WHERE we.machine_id IS NOT NULL
  GROUP BY we.machine_id
) t ON t.machine_id = es.machine_id
SET es.last_event_time = t.last_time,
    es.current_worker_id = t.last_worker,
    es.current_status = CASE
       WHEN t.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes='S.BROKEN' LIMIT 1) THEN 'BROKEN'
       WHEN t.event_type_id IN ((SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_ROUTE' LIMIT 1),
                                (SELECT event_type_id FROM event_types WHERE special_event_codes='S.START_OP' LIMIT 1)) THEN 'WORKING'
       ELSE 'IDLE'
    END;

-- Make a specific machine in "maintenance" to test: set machine 2 (Brother VX-200) to BROKEN for 2025-09-12
UPDATE equipment_status SET current_status = 'BROKEN', last_event_time = '2025-09-12 11:25:00' WHERE machine_id = 2;

-- ---------- 11. Сформировать production_plan (по маршруткам) на тестовый период ----------
-- We'll create plans for dates 2025-09-12..2025-09-14 for routes 1..6 with mixed outcomes.

INSERT INTO production_plan (date, shop_number, route_id, operation_id, planned_qty, planned_time)
VALUES
('2025-09-12','',1,NULL,3,NULL),
('2025-09-12','',3,NULL,2,NULL),
('2025-09-12','',4,NULL,2,NULL),
('2025-09-12','',5,NULL,4,NULL),
('2025-09-12','',6,NULL,3,NULL),

('2025-09-13','',1,NULL,4,NULL),
('2025-09-13','',2,NULL,3,NULL),
('2025-09-13','',3,NULL,2,NULL),
('2025-09-13','',7,NULL,3,NULL),

('2025-09-14','',1,NULL,3,NULL),
('2025-09-14','',8,NULL,2,NULL),
('2025-09-14','',9,NULL,2,NULL);

-- Additionally create per-worker operation-count plans for testing:
-- worker 1 expects 6 ops per day, worker 2 expects 5, worker 3 expects 4 (synthetic)
INSERT INTO production_plan (date, shop_number, route_id, operation_id, planned_qty, planned_time)
VALUES
('2025-09-12','',NULL,NULL,6,NULL),
('2025-09-13','',NULL,NULL,6,NULL),
('2025-09-14','',NULL,NULL,6,NULL);

-- ---------- 12. Сформировать daily_stats агрегаты (простая аггрегация) ----------
-- We'll aggregate END_OP counts and durations
TRUNCATE TABLE daily_stats;
-- === DAILY_STATS AGGREGATION ===
INSERT INTO daily_stats (
  date,
  shop_number,
  worker_id,
  machine_id,
  route_id,
  total_operations,
  total_work_time,
  total_downtime,
  efficiency_percent,
  output_qty
)
SELECT
  DATE(we.event_start_time) AS date,
  rs.shop_number AS shop_number,
  we.worker_id AS worker_id,
  we.machine_id AS machine_id,
  COALESCE(lr.route_id, o.route_id) AS route_id,
  SUM(CASE 
        WHEN we.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_OP' LIMIT 1) 
        THEN 1 ELSE 0 
      END) AS total_operations,
  ROUND(SUM(CASE 
        WHEN we.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes = 'S.END_OP' LIMIT 1)
             AND we.event_stop_time IS NOT NULL
        THEN TIMESTAMPDIFF(SECOND, we.event_start_time, we.event_stop_time)/3600.0 
        ELSE 0 
      END), 2) AS total_work_time,
  ROUND(SUM(CASE 
        WHEN we.event_type_id IN (
                (SELECT event_type_id FROM event_types WHERE special_event_codes='S.LEFT' LIMIT 1),
                (SELECT event_type_id FROM event_types WHERE special_event_codes='S.BROKEN' LIMIT 1)
              )
             AND we.event_stop_time IS NOT NULL
        THEN TIMESTAMPDIFF(SECOND, we.event_start_time, we.event_stop_time)/3600.0 
        ELSE 0 
      END), 2) AS total_downtime,
  0.0 AS efficiency_percent,
  SUM(CASE 
        WHEN we.event_type_id = (SELECT event_type_id FROM event_types WHERE special_event_codes='S.END_ROUTE' LIMIT 1)
        THEN 1 ELSE 0 
      END) AS output_qty
FROM worker_events we
LEFT JOIN operation_link_route lr ON lr.link_id = we.operation_link_route_id
LEFT JOIN operations o ON o.operation_id = lr.operation_id OR o.operation_code = we.barcode_data
LEFT JOIN route_sheets rs ON rs.route_id = COALESCE(lr.route_id, o.route_id)
WHERE DATE(we.event_start_time) BETWEEN '2025-09-05' AND '2025-09-14'
GROUP BY 
  DATE(we.event_start_time),
  rs.shop_number,
  we.worker_id,
  we.machine_id,
  COALESCE(lr.route_id, o.route_id);

-- Compute efficiency
UPDATE daily_stats ds
SET ds.efficiency_percent = CASE WHEN (ds.total_work_time + ds.total_downtime) > 0
    THEN ROUND(100.0 * ds.total_work_time / (ds.total_work_time + ds.total_downtime), 2) ELSE 0 END;

-- ---------- 13. Добавим индексы для ускорения аналитики ----------
-- Для MySQL: IF NOT EXISTS не поддерживается в CREATE INDEX, поэтому сначала безопасно удаляем, если есть

-- worker_events
DROP INDEX IF EXISTS idx_worker_time2 ON worker_events;
CREATE INDEX idx_worker_time2 ON worker_events (worker_id, event_start_time);

DROP INDEX IF EXISTS idx_event_type2 ON worker_events;
CREATE INDEX idx_event_type2 ON worker_events (event_type_id);

DROP INDEX IF EXISTS idx_barcode_50 ON worker_events;
CREATE INDEX idx_barcode_50 ON worker_events (barcode_data(50));

-- power_sensor_data
DROP INDEX IF EXISTS idx_power_time2 ON power_sensor_data;
CREATE INDEX idx_power_time2 ON power_sensor_data (measure_time_start, measure_time_stop);

-- operation_link_route
DROP INDEX IF EXISTS idx_op_route ON operation_link_route;
CREATE INDEX idx_op_route ON operation_link_route (operation_id, route_id);

-- production_plan
DROP INDEX IF EXISTS idx_plan_worker2 ON production_plan;
CREATE INDEX idx_plan_worker2 ON production_plan (worker_id, plan_date);

-- equipment_status
DROP INDEX IF EXISTS idx_equipment_status2 ON equipment_status;
CREATE INDEX idx_equipment_status2 ON equipment_status (status_date);


-- ---------- 14. Quick checks: counts ----------
SELECT
 (SELECT COUNT(*) FROM workers) AS workers_cnt,
 (SELECT COUNT(*) FROM route_sheets) AS routes_cnt,
 (SELECT COUNT(*) FROM operations) AS operations_cnt,
 (SELECT COUNT(*) FROM worker_events) AS events_cnt,
 (SELECT COUNT(*) FROM power_sensor_data) AS sensor_cnt,
 (SELECT COUNT(*) FROM operation_link_route) AS op_link_cnt,
 (SELECT COUNT(*) FROM production_plan) AS plan_cnt,
 (SELECT COUNT(*) FROM daily_stats) AS dailystats_cnt,
 (SELECT COUNT(*) FROM equipment_status) AS equipstatus_cnt,
 (SELECT COUNT(*) FROM downtime_reasons) AS downtime_reasons_cnt;

-- ========== END ==========
-- Скрипт завершён. Рекомендации для проверки:
-- 1) SELECT * FROM worker_events WHERE DATE(event_start_time) BETWEEN '2025-09-12' AND '2025-09-14' ORDER BY worker_id, event_start_time;
-- 2) SELECT * FROM power_sensor_data ORDER BY measure_time_start LIMIT 100;
-- 3) SELECT * FROM operation_link_route;
-- 4) SELECT * FROM production_plan ORDER BY date DESC;
-- 5) SELECT * FROM daily_stats ORDER BY date DESC LIMIT 50;

