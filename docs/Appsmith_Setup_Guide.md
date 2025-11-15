# Настройка API для диаграммы машин в Appsmith

## Проблема: "MachineChartAPI is not defined"

Эта ошибка означает, что в Appsmith нужно сначала создать API подключение.

## Пошаговая настройка:

### 1. Убедитесь что Flask сервер запущен
```bash
python run.py
```
Должно показать: `Running on http://127.0.0.1:5000` или `Running on http://localhost:5000`

### 2. Создание API в Appsmith

1. **Откройте Appsmith**
2. **Перейдите в раздел "APIs"** (обычно слева в панели)
3. **Нажмите "+" или "New API"**
4. **Настройте API:**
   - **Name**: `MachineChartAPI`
   - **Method**: `GET`
   - **URL**: `http://ваш_сервер:5000/api/machine-chart`
   
   Где `ваш_сервер` - это:
   - `localhost` если Appsmith и Flask на одной машине
   - `127.0.0.1` 
   - IP адрес вашего компьютера если Appsmith в облаке

### 3. Тестирование API в Appsmith

1. **Нажмите "Run"** в интерфейсе API
2. **Проверьте Response** - должен быть JSON вида:
   ```json
   {
     "chartData": [
       {"x": "MCH-003", "y": 9786.0, "color": "#4ecdc4"},
       {"x": "MCH-001", "y": 9102.0, "color": "#4ecdc4"},
       {"x": "MCH-002", "y": 8320.0, "color": "#4ecdc4"}
     ],
     "title": "Время работы машин с последнего ТО",
     "xAxisLabel": "Номер машины",
     "yAxisLabel": "Время работы (часы)"
   }
   ```

### 4. Настройка Chart widget

После создания API можете использовать:

- **Chart series → Series data**: `{{MachineChartAPI.data.chartData}}`
- **Title**: `{{MachineChartAPI.data.title}}`
- **X-axis label**: `{{MachineChartAPI.data.xAxisLabel}}`
- **Y-axis label**: `{{MachineChartAPI.data.yAxisLabel}}`

### 5. Возможные проблемы:

#### A. CORS ошибка
Если видите CORS ошибку, добавьте в `app.py`:
```python
from flask_cors import CORS
CORS(app)
```

#### B. Сервер недоступен
- Проверьте что Flask запущен: `python run.py`
- Проверьте что порт 5000 не заблокирован
- Попробуйте открыть в браузере: `http://localhost:5000/api/machine-chart`

#### C. Неправильный URL
Если Appsmith в облаке, а Flask на локальном компьютере:
- Используйте внешний IP вашего компьютера
- Или разверните Flask на доступном сервере

### 6. Для выделения выбранной машины

Добавьте параметр к URL API:
```
http://ваш_сервер:5000/api/machine-chart?selected_machine_id={{Table1.selectedRow.machine_id}}
```

### 7. Проверка работы endpoint вручную

Откройте в браузере:
```
http://localhost:5000/api/machine-chart
```

Должен показать JSON с данными машин.