# API для диаграммы машин в Appsmith

## Endpoint: `/api/machine-chart`

### Описание
Возвращает данные о времени работы швейных машин с последнего ТО, отсортированные по `running_time` в убывающем порядке, в формате готовом для Chart widget в Appsmith.

### Параметры
- `selected_machine_id` (опционально) - ID машины для выделения цветом

### Примеры использования

#### 1. Базовый запрос
```
GET /api/machine-chart
```

#### 2. С выбранной машиной
```
GET /api/machine-chart?selected_machine_id=2
```

### Формат ответа
```json
{
  "chartData": [
    {"x": "MCH-003", "y": 9786.0, "color": "#4ecdc4"},
    {"x": "MCH-001", "y": 9102.0, "color": "#4ecdc4"}, 
    {"x": "MCH-002", "y": 8320.0, "color": "#ff6b6b"}
  ],
  "title": "Время работы машин с последнего ТО",
  "xAxisLabel": "Номер машины",
  "yAxisLabel": "Время работы (часы)",
  "selectedMachineId": 2,
  "totalMachines": 3,
  "machines": [...]
}
```

## Настройка Chart widget в Appsmith

### 1. Создание API
1. Создайте новый API с именем `MachineChartAPI`
2. URL: `{{appsmith.URL}}/api/machine-chart`
3. Method: GET
4. При необходимости добавьте параметр: `?selected_machine_id={{Table1.selectedRow.machine_id}}`

### 2. Настройка Chart widget

#### Data Section:
- **Chart type**: Column chart
- **Chart series** → **Series data**: 
  ```javascript
  {{MachineChartAPI.data.chartData}}
  ```

#### General Section:
- **Title**: 
  ```javascript
  {{MachineChartAPI.data.title}}
  ```
- **Allow scroll**: ✅ включить (для большого количества машин)

#### Axis Section:
- **x-axis label**: 
  ```javascript
  {{MachineChartAPI.data.xAxisLabel}}
  ```
- **y-axis label**: 
  ```javascript
  {{MachineChartAPI.data.yAxisLabel}}
  ```
- **x-axis label orientation**: Auto или Slant (для читаемости номеров машин)

### 3. Выделение выбранной машины
Машина автоматически выделяется красным цветом (`#ff6b6b`) если передан параметр `selected_machine_id`. Остальные машины отображаются бирюзовым цветом (`#4ecdc4`).

### 4. Интеграция с таблицей машин
Если у вас есть таблица с машинами, используйте:
```javascript
{{appsmith.URL}}/api/machine-chart?selected_machine_id={{MachinesTable.selectedRow.machine_id}}
```

### 5. Прокрутка к выбранной машине
Chart widget автоматически покажет выбранную машину благодаря включенной опции **Allow scroll**.

## Цвета
- **Обычная машина**: `#4ecdc4` (бирюзовый)
- **Выбранная машина**: `#ff6b6b` (красный)

## Сортировка
Машины отсортированы по убыванию времени работы (`running_time DESC`), то есть машины с наибольшей наработкой отображаются первыми.