# 📊 Диаграмма анализа рабочего времени работника

## Описание

Система для анализа распределения рабочего времени работника за выбранный период (день, неделя, месяц).

Анализируемые метрики:
- ⏰ **Время авторизации** - общее время нахождения работника в системе
- 🚐 **Время на маршрутках** - время выполнения маршрутов
- ⚙️ **Время на операциях** - время выполнения операций
- ⚡ **Активность тока** - время когда был зафиксирован ток (работа оборудования)

---

## 🔧 Backend (Flask)

### 1. Файлы добавлены:
- `api_worker_stats.py` - новый blueprint с API endpoints

### 2. Endpoints:

#### GET `/api/worker/stats`
Получить статистику одного работника

**Параметры:**
- `worker_id` (required) - ID работника
- `period` (optional) - период: `day`, `week`, `month` (по умолчанию `day`)

**Пример запроса:**
```
GET http://localhost:5000/api/worker/stats?worker_id=Иванов%20И.И.&period=day
```

**Пример ответа:**
```json
{
  "worker_id": "Иванов И.И.",
  "period": "day",
  "start_date": "2025-10-18T00:00:00",
  "end_date": "2025-10-19T00:00:00",
  "stats": {
    "auth_time": 28800,
    "routes_time": 14400,
    "operations_time": 10800,
    "current_activity_time": 7200
  },
  "stats_hours": {
    "auth_time": 8.0,
    "routes_time": 4.0,
    "operations_time": 3.0,
    "current_activity_time": 2.0
  }
}
```

#### GET `/api/workers/stats/batch`
Получить статистику всех работников (для сравнения)

**Параметры:**
- `period` (optional) - период: `day`, `week`, `month`

---

## 🎨 Frontend (Appsmith)

### 1. Создать Queries:

#### **GetWorkerStats** (REST API)
```
URL: {{backendUrl}}/api/worker/stats
Method: GET
Query Params:
  - worker_id: {{this.params.worker_id}}
  - period: {{this.params.period}}
Run API on Page Load: false
```

### 2. Создать JSObject: **WorkerStatsLogic**

Скопировать содержимое файла: `appsmith_jsObjects/WorkerStatsLogic.js`

### 3. Создать UI элементы:

#### **WorkerSelect** (Select виджет)
```
Label: Работник
Options: {{GetWorkers.data.map(w => ({ label: w, value: w }))}}
Default Value: (пусто)
```

#### **StatsPeriodSelect** (Select виджет)
```
Label: Период
Options:
[
  { "label": "День", "value": "day" },
  { "label": "Неделя", "value": "week" },
  { "label": "Месяц", "value": "month" }
]
Default Value: day
```

#### **LoadStatsBtn** (Button виджет)
```
Label: Показать статистику
onClick: WorkerStatsLogic.loadStats()
```

### 4. Создать Custom Widget: **WorkerStatsChart**

**JavaScript:**
Скопировать содержимое файла: `static/js/WorkerStatsChart.js`

**Default model:**
```javascript
{{appsmith.store.workerStatsModel || {}}}
```

**Размеры:**
- Height: 400px
- Width: Fill container

---

## 📐 Layout страницы (пример)

```
┌─────────────────────────────────────────┐
│  Работник: [Выпадающий список]          │
│  Период:   [День ▼]                     │
│  [Показать статистику]                  │
├─────────────────────────────────────────┤
│                                         │
│  Анализ рабочего времени                │
│  ┌───────────────────────────────────┐  │
│  │        Работник: Иванов И.И.      │  │
│  │           Период: день            │  │
│  │                                   │  │
│  │  ┌──┐  ┌──┐  ┌──┐  ┌──┐          │  │
│  │  │██│  │██│  │██│  │██│          │  │
│  │  │██│  │  │  │  │  │  │          │  │
│  │  └──┘  └──┘  └──┘  └──┘          │  │
│  │  Авт. Марш. Опер. Ток            │  │
│  └───────────────────────────────────┘  │
│                                         │
└─────────────────────────────────────────┘
```

---

## 🚀 Запуск

### Backend:
```bash
# Убедитесь что Flask запущен
python app.py
```

### Проверка API:
```bash
curl "http://localhost:5000/api/worker/stats?worker_id=Иванов%20И.И.&period=day"
```

### Appsmith:
1. Создайте новую страницу "Worker Stats"
2. Добавьте все элементы UI из инструкции выше
3. Создайте Custom Widget с кодом из `WorkerStatsChart.js`
4. Нажмите "Показать статистику"

---

## 🎯 Дополнительные возможности

### Добавить таблицу с детальной информацией:

Создать Table виджет под диаграммой:

**Table Data:**
```javascript
{{
  (() => {
    const data = appsmith.store.workerStatsModel;
    if (!data || !data.stats_hours) return [];
    
    const s = data.stats_hours;
    return [
      { metric: "Авторизация", hours: s.auth_time, percent: 100 },
      { metric: "Маршрутки", hours: s.routes_time, percent: Math.round((s.routes_time / s.auth_time) * 100) },
      { metric: "Операции", hours: s.operations_time, percent: Math.round((s.operations_time / s.auth_time) * 100) },
      { metric: "Активность тока", hours: s.current_activity_time, percent: Math.round((s.current_activity_time / s.auth_time) * 100) }
    ];
  })()
}}
```

**Columns:**
- `metric` - Метрика
- `hours` - Время (часы)
- `percent` - % от времени авторизации

---

## 🐛 Troubleshooting

### Ошибка "worker_id parameter is required"
- Убедитесь что выбран работник в `WorkerSelect`

### Диаграмма не отображается
- Проверьте консоль браузера (F12) → ищите ошибки `[WorkerStatsChart]`
- Убедитесь что в Default model виджета: `{{appsmith.store.workerStatsModel || {}}}`

### API возвращает пустые данные
- Проверьте что в БД есть данные за выбранный период
- Проверьте названия таблиц в `db_constants.py`

---

## 📊 Пример данных

**Типичный рабочий день (8 часов авторизации):**
- Авторизация: 8.0 ч (100%)
- Маршрутки: 4.5 ч (56%)
- Операции: 2.5 ч (31%)
- Активность тока: 1.8 ч (22%)

**Интерпретация:**
- Работник был в системе 8 часов
- Из них 4.5 часа ездил по маршрутам
- 2.5 часа выполнял операции
- Оборудование работало (был ток) 1.8 часа
- Остальное время - простой/перерывы

---

## 🎨 Кастомизация цветов

В `WorkerStatsChart.js` измените массив `colors`:

```javascript
var colors = [
  'rgba(54, 162, 235, 0.8)',   // Синий - авторизация
  'rgba(255, 99, 132, 0.8)',   // Красный - маршрутки  
  'rgba(75, 192, 192, 0.8)',   // Зелёный - операции
  'rgba(255, 206, 86, 0.8)'    // Жёлтый - активность тока
];
```

---

## ✅ Готово!

Теперь у вас есть полноценная система анализа рабочего времени! 🎉
