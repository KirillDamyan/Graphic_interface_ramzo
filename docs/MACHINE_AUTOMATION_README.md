# 🔧 Автоматизация обновления наработки швейных машин

## 📋 Описание задачи

Каждый день в **21:00** автоматически обновлять колонку `running_time` в таблице швейных машин. 

**Алгоритм:**
1. Для каждой машины находим все `worker_events` с её `machine_id`
2. Берём только события после даты `last_tech_service` 
3. Для этих событий находим все `power_sensor_data`
4. Складываем все промежутки `measure_time_stop - measure_time_start`
5. Конвертируем в часы и сохраняем в `running_time`

---

## 🛠️ Способ 1: MySQL Event Scheduler (рекомендуется)

### Установка:
1. **Откройте DBeaver**, подключитесь к БД
2. **Выполните скрипт** `Machine_Running_Time_Automation.sql`
3. **Проверьте статус:**
   ```sql
   SHOW VARIABLES LIKE 'event_scheduler';
   SHOW EVENTS LIKE 'daily_machine_running_time_update';
   ```

### Что создаётся:
- ✅ **Stored Procedure** `UpdateMachineRunningTime()` - основная логика
- ✅ **MySQL Event** `daily_machine_running_time_update` - запуск каждый день в 21:00
- ✅ **Таблица** `automation_log` - логирование операций
- ✅ **Колонка** `last_running_update` - время последнего обновления

### Управление:
```sql
-- Отключить автоматизацию
ALTER EVENT daily_machine_running_time_update DISABLE;

-- Включить автоматизацию
ALTER EVENT daily_machine_running_time_update ENABLE;

-- Ручной запуск для тестирования
CALL UpdateMachineRunningTime();

-- Проверка результатов
SELECT machine_id, machine_name, running_time, last_running_update 
FROM sewing_machines ORDER BY machine_id;

-- Просмотр логов
SELECT * FROM automation_log ORDER BY log_time DESC LIMIT 10;
```

---

## 🐍 Способ 2: Python скрипт + Task Scheduler

### Установка:
1. **Убедитесь**, что файлы `db.py` и `db_constants.py` настроены корректно
2. **Протестируйте скрипт:**
   ```powershell
   cd "c:\Users\K.Damyan\YandexDisk\victoriyas_line\scanbox\repo\Graphic_interface"
   python update_machine_running_time.py
   ```
3. **Настройте Task Scheduler:**

### Настройка Task Scheduler (Windows):
1. **Откройте** "Планировщик заданий" (Task Scheduler)
2. **Создать простую задачу** → **Далее**
3. **Имя:** "Обновление наработки машин" → **Далее**
4. **Триггер:** "Ежедневно" → **Далее**
5. **Время:** 21:00 → **Далее**
6. **Действие:** "Запустить программу" → **Далее**
7. **Программа:** `python.exe`
8. **Аргументы:** `update_machine_running_time.py`
9. **Рабочая папка:** `c:\Users\K.Damyan\YandexDisk\victoriyas_line\scanbox\repo\Graphic_interface`
10. **Готово**

### Логи Python:
- **Файл:** `machine_running_time.log`
- **Консоль:** Выводится информация о процессе
- **БД:** Записи в таблицу `automation_log`

---

## 📊 Структура данных

### Таблица `sewing_machines` (или `machines`):
```sql
machine_id           INT           -- ID машины
machine_name         VARCHAR(255)  -- Название модели
running_time         DECIMAL(10,2) -- Наработка в часах (обновляется автоматически)
last_tech_service    DATETIME      -- Дата последнего ТО
last_running_update  DATETIME      -- Когда последний раз обновлялась наработка
```

### Таблица `automation_log`:
```sql
log_id            INT           -- ID записи
log_time          DATETIME      -- Время операции
procedure_name    VARCHAR(100)  -- Имя процедуры
message           TEXT          -- Сообщение/результат
```

---

## 🔍 Проверка работы

### После установки проверьте:

```sql
-- 1. Статус Event Scheduler
SHOW VARIABLES LIKE 'event_scheduler';

-- 2. Наличие Event
SHOW EVENTS;

-- 3. Тестовый запуск
CALL UpdateMachineRunningTime();

-- 4. Результаты обновления
SELECT 
    machine_id,
    machine_name,
    running_time,
    last_tech_service,
    last_running_update
FROM sewing_machines;

-- 5. Логи операций
SELECT * FROM automation_log 
ORDER BY log_time DESC 
LIMIT 10;
```

### Проверка расчётов:
```sql
-- Ручная проверка наработки для машины ID=1
SELECT 
    we.machine_id,
    COUNT(psd.sensor_id) as sensor_records,
    SUM(TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)) as total_seconds,
    ROUND(SUM(TIMESTAMPDIFF(SECOND, psd.measure_time_start, psd.measure_time_stop)) / 3600.0, 2) as total_hours
FROM power_sensor_data psd
JOIN worker_events we ON psd.event_id = we.event_id
JOIN sewing_machines sm ON we.machine_id = sm.machine_id
WHERE we.machine_id = 1
  AND psd.measure_time_start >= COALESCE(sm.last_tech_service, '1970-01-01')
  AND psd.no_operation = 0
GROUP BY we.machine_id;
```

---

## ⚠️ Важные замечания

### 1. **Названия таблиц:**
- В схеме v2.1: `sewing_machines`
- В старых скриптах: `machines`
- Скрипты автоматически определяют правильное название

### 2. **Права доступа:**
- Для Event Scheduler нужны права `EVENT`
- Для Python нужен доступ к БД через `db_constants.py`

### 3. **Безопасность:**
- Все операции логируются
- Используются транзакции
- Rollback при ошибках

### 4. **Производительность:**
- Процедура запускается ночью (21:00)
- Обрабатывает только изменения с последнего ТО
- Индексы на `event_id`, `machine_id`, `measure_time_start`

---

## 🚀 Рекомендации

1. **Используйте MySQL Event Scheduler** - более надёжно
2. **Проверьте часовой пояс** сервера БД
3. **Мониторьте логи** `automation_log`
4. **Делайте бэкапы** перед первым запуском
5. **Тестируйте** ручным вызовом `CALL UpdateMachineRunningTime();`

---

## 📞 Troubleshooting

### Event Scheduler не работает:
```sql
-- Включить Event Scheduler
SET GLOBAL event_scheduler = ON;

-- Проверить статус
SHOW PROCESSLIST;
```

### Python скрипт падает:
- Проверьте `db_constants.py`
- Убедитесь в доступности БД
- Проверьте логи в `machine_running_time.log`

### Неправильные расчёты:
- Проверьте данные в `power_sensor_data`
- Убедитесь в корректности `last_tech_service`
- Проверьте фильтр `no_operation = 0`

---

✅ **Готово к использованию!**