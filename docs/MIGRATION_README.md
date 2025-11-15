# Миграция БД Scanbox v2 → v2.1

## 📋 Что изменилось

### 1. Таблица `operation_link_route`
**Было:**
```sql
CREATE TABLE operation_link_route (
    link_id INT PRIMARY KEY,
    route_id INT,
    operation_id INT,
    created_by_worker_id INT,  ← УБРАНО
    created_at DATETIME,        ← УБРАНО
    ...
)
```

**Стало:**
```sql
CREATE TABLE operation_link_route (
    link_id INT PRIMARY KEY,
    route_id INT,
    operation_id INT,
    UNIQUE (route_id, operation_id)
)
```

**Причина:** Метаданные `created_by_worker_id` и `created_at` не нужны для бизнес-логики.

---

### 2. Таблица `operations`
**Было:**
```sql
CREATE TABLE operations (
    operation_id INT PRIMARY KEY,
    operation_name VARCHAR(255),
    route_id INT,  ← УБРАНО
    operation_code VARCHAR(50),
    ...
)
```

**Стало:**
```sql
CREATE TABLE operations (
    operation_id INT PRIMARY KEY,
    operation_name VARCHAR(255),
    operation_code VARCHAR(50),
    ...
)
```

**Причина:** Операции - это **справочник**, который **не привязан к конкретной маршрутке**. Связь операций с маршрутками теперь **только через** `operation_link_route`.

---

### 3. Таблица `production_plan`
**Было:**
```sql
CREATE TABLE production_plan (
    plan_id INT PRIMARY KEY,
    date DATE,
    route_id INT,      ← УБРАНО
    operation_id INT,  ← УБРАНО
    planned_qty INT,
    ...
)
```

**Стало:**
```sql
CREATE TABLE production_plan (
    plan_id INT PRIMARY KEY,
    date DATE,
    operation_link_route_id INT,  ← ДОБАВЛЕНО
    planned_qty INT,
    ...
)
```

**Причина:** План всегда задаётся для **конкретной связки** (маршрутка + операция), поэтому логично хранить прямую ссылку на `operation_link_route.link_id`.

---

## 🔧 Как применить миграцию

### Вариант 1: Миграция существующей БД (scanbox_db_v2)

1. **Сделайте бэкап через DBeaver:**
   - Правой кнопкой на БД `scanbox_db_v2`
   - Выберите **"Tools → Export Data"**
   - Выберите **"SQL"** формат
   - Сохраните как `backup_before_migration.sql`
   
   **Альтернативно через командную строку PowerShell:**
   ```powershell
   # Перейдите в папку проекта
   cd "c:\Users\K.Damyan\YandexDisk\victoriyas_line\scanbox\repo\Graphic_interface"
   
   # Создайте бэкап
   mysqldump -u root -p scanbox_db_v2 > backup_before_migration.sql
   
   # Проверьте, что файл создался
   dir backup_before_migration.sql
   ```

2. **Откройте DBeaver**, подключитесь к БД `scanbox_db_v2`

3. **Выполните скрипт миграции:**
   - Откройте файл `Migration_v2_cleanup.sql`
   - Выделите ВСЁ (Ctrl+A)
   - Выполните (Ctrl+Enter или F5)

4. **Проверьте результат:**
   ```sql
   USE scanbox_db_v2;
   
   -- Проверьте structure таблиц
   DESCRIBE operation_link_route;
   DESCRIBE operations;
   DESCRIBE production_plan;
   
   -- Убедитесь, что route_id удалён из operations
   SHOW COLUMNS FROM operations LIKE 'route_id';
   -- Должно вернуть: Empty set (пустой результат)
   
   -- Убедитесь, что созданы новые колонки
   SHOW COLUMNS FROM production_plan LIKE 'operation_link_route_id';
   -- Должно показать новую колонку
   ```

5. **Обновите название БД** (опционально):
   ```sql
   RENAME DATABASE scanbox_db_v2 TO scanbox_db_v2_1;
   -- или в настройках DBeaver
   ```

---

### Вариант 2: Создание новой БД (scanbox_db_v2_1) с нуля

1. **Откройте DBeaver**

2. **Выполните скрипт создания:**
   - Откройте файл `Script_create_DB_v2_1.sql`
   - Выделите ВСЁ (Ctrl+A)
   - Выполните (Ctrl+Enter)

3. **Заполните данными:**
   - Откройте файл `Script_fill_scanbox_v2_full_init.sql`
   - **Замените** в начале:
     ```sql
     USE scanbox_db_v2;  -- было
     ```
     на:
     ```sql
     USE scanbox_db_v2_1;  -- стало
     ```
   - Выполните скрипт

4. **Обновите подключение в приложении:**
   - В `db.py` измените:
     ```python
     DB_NAME = 'scanbox_db_v2_1'  # было: scanbox_db_v2
     ```

---

## 📊 Диаграмма связей (после миграции)

```
┌──────────────┐          ┌────────────────────┐
│ route_sheets │          │   operations       │
│              │          │   (справочник)     │
│ - route_id   │          │                    │
│ - route_code │          │ - operation_id     │
│ - route_name │          │ - operation_code   │
└──────┬───────┘          │ - operation_name   │
       │                  │ - norm_time        │
       │                  └─────────┬──────────┘
       │                            │
       │    ┌──────────────────────┐│
       │    │                      ││
       └───►│ operation_link_route ││
            │  (связка M:N)        ││
            │                      ◄┘
            │ - link_id            │
            │ - route_id (FK)      │
            │ - operation_id (FK)  │
            └───────┬──────────────┘
                    │
                    │
       ┌────────────▼──────────────┐
       │   production_plan         │
       │                           │
       │ - plan_id                 │
       │ - operation_link_route_id │ ← FK на link_id
       │ - date                    │
       │ - planned_qty             │
       └───────────────────────────┘
```

---

## ✅ Преимущества новой структуры

1. **Упрощение:** Убраны лишние метаданные
2. **Нормализация:** Операции теперь настоящий справочник (без дублирования route_id)
3. **Логичность:** План ссылается на связку (link_id), а не на два отдельных ключа
4. **Целостность:** Меньше FK → проще поддержка

---

## 🔄 Откат миграции

Если что-то пошло не так:

```powershell
# Перейдите в папку проекта
cd "c:\Users\K.Damyan\YandexDisk\victoriyas_line\scanbox\repo\Graphic_interface"

# Восстановление из бэкапа
mysql -u root -p scanbox_db_v2 < backup_before_migration.sql
```

---

## 📝 Обновление кода приложения

После миграции проверьте:

1. **SQL-запросы в Flask:**
   - Замените все `operations.route_id` на JOIN с `operation_link_route`
   - Замените `production_plan.route_id, production_plan.operation_id` на `production_plan.operation_link_route_id`

2. **Пример:**
   ```python
   # Было:
   SELECT o.* FROM operations o WHERE o.route_id = %s
   
   # Стало:
   SELECT o.* 
   FROM operations o
   JOIN operation_link_route olr ON o.operation_id = olr.operation_id
   WHERE olr.route_id = %s
   ```

---

## 📞 Вопросы?

Если что-то непонятно - спрашивайте! 🚀
