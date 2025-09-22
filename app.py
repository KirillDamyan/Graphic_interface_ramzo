from flask import Flask, render_template, jsonify, request
import mysql.connector
from mysql.connector import Error
import json
# Запуск БД в cmd
# mysql -u root -p
app = Flask(__name__)
def get_db_connection():
    """Создаёт подключение к базе newgen"""
    try:
        connection = mysql.connector.connect(
            host='localhost',
            user='root',
            password='MySQLPass1488',
            database='scanbox_db'
        )
        if connection.is_connected():
            print("✅ Подключение к базе 'scanbox_db' установлено")
            return connection
    except Error as e:
        print("❌ Ошибка подключения:", e)
        return None

@app.route('/')
def index():
    conn = get_db_connection()
    cursor = conn.cursor()

    # Получаем уникальные имена работников из workers
    cursor.execute("SELECT worker_name FROM workers ORDER BY worker_name")
    workers = [row[0] for row in cursor.fetchall()]

    # получаем    маршрутки из route_sheets
    cursor.execute("SELECT route_name FROM route_sheets ORDER BY route_name")
    routes = [row[0] for row in cursor.fetchall()]
    # Получаем машинки — формат: "инвентарный номер (модель)"
    # cursor.execute("SELECT CONCAT(machine_number, ' (', machine_name, ')') AS machine_display FROM sewing_machines ORDER BY machine_number")
    # machines = [row[0] for row in cursor.fetchall()]

    cursor.execute("SELECT machine_id, machine_number, machine_name FROM sewing_machines ORDER BY machine_number")
    # print("🔍 DEBUG: Получены машинки:", machines_data)  # ← Это выведет в терминал

    machines_data = []
    for mid, num, name in cursor.fetchall():
        display_name = f"{num} ({name})" if num and name else (num or name or "Неизвестная машина")
        machines_data.append({
            "id": mid,
            "number": num,
            "name": name,
            "displayName": display_name
        })
    conn.close()

    # Преобразуем machines_data в JSON строку для передачи в шаблон
    machines_json = json.dumps(machines_data, ensure_ascii=False)

    return render_template('index.html',
                           workers=workers,
                           routes=routes,
                           machines=machines_json)  # Передаем как JSON строку


# API для фильтрации работников (пока не используем, но подготовим)
@app.route('/api/workers')
def api_workers():
    search = request.args.get('q', '').lower()
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT worker_name FROM workers ORDER BY worker_name")
    workers = [row[0] for row in cursor.fetchall()]
    conn.close()
    if search:
        workers = [w for w in workers if search in w.lower()]
    return jsonify(workers)


# 👇PI для фильтрации маршруток
@app.route('/api/routes')
def api_routes():
    search = request.args.get('q', '').lower()
    conn = get_db_connection()
    cursor = conn.cursor()
    cursor.execute("SELECT route_name FROM route_sheets ORDER BY route_name")
    routes = [row[0] for row in cursor.fetchall()]
    conn.close()
    if search:
        routes = [r for r in routes if search in r.lower()]
    return jsonify(routes)


@app.route('/api/power')
@app.route('/api/power')
def api_power():
    # oo1: API для выдачи графика тока
    worker = request.args.get('worker', '')
    route = request.args.get('route', '')
    machine = request.args.get('machine', '')
    period = request.args.get('period', 'day')

    print(f"DEBUG: Получены параметры: worker={worker}, route={route}, machine={machine}, period={period}")

    conn = get_db_connection()
    if not conn:
        return jsonify({"error": "Database connection failed"}), 500
    cursor = conn.cursor()

    # Определяем период запроса
    from datetime import datetime, timedelta

    if period == 'day':
        # Находим последний рабочий день для выбранного работника
        cursor.execute("""
            SELECT MAX(we.event_start_time) 
            FROM worker_events we 
            JOIN workers w ON we.worker_id = w.worker_id 
            WHERE w.worker_name = %s AND we.event_type_id IN (3, 5)
        """, (worker,))
        last_work_date_result = cursor.fetchone()
        last_work_date = last_work_date_result[0] if last_work_date_result and last_work_date_result[0] else None

        if last_work_date:
            # Используем последний рабочий день
            time_start = last_work_date.replace(hour=0, minute=0, second=0, microsecond=0)
            time_end = time_start + timedelta(days=1)
            print(f"DEBUG: Используем последний рабочий день: {time_start} - {time_end}")
        else:
            # Если нет данных, используем текущий день
            time_start = datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
            time_end = time_start + timedelta(days=1)
            print(f"DEBUG: Нет данных о работе, используем текущий день: {time_start} - {time_end}")

    elif period == 'week':
        time_end = datetime.now().replace(hour=23, minute=59, second=59, microsecond=999999)
        time_start = time_end - timedelta(days=7)
        print(f"DEBUG: Период неделя: {time_start} - {time_end}")

    elif period == 'month':
        time_end = datetime.now().replace(hour=23, minute=59, second=59, microsecond=999999)
        time_start = time_end - timedelta(days=30)
        print(f"DEBUG: Период месяц: {time_start} - {time_end}")
    else:
        # По умолчанию день
        time_start = datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
        time_end = time_start + timedelta(days=1)

    # Выбираем разные запросы в зависимости от периода
    if period in ['week', 'month']:
        # Агрегированный запрос для длительных периодов - ИСПРАВЛЕННЫЙ
        query = """
        SELECT 
            DATE(ps.measure_time_start) as day,
            HOUR(ps.measure_time_start) as hour,
            AVG(ps.current_value_mean) as avg_current,
            MAX(ps.current_value_mean) as max_current,
            MIN(ps.current_value_mean) as min_current,
            GROUP_CONCAT(DISTINCT we.barcode_data) as operations,
            MAX(sm.machine_number) as machine_number,  -- Используем агрегирующую функцию
            MAX(sm.machine_name) as machine_name       -- Используем агрегирующую функцию
        FROM power_sensor_data ps
        JOIN worker_events we ON ps.event_id = we.event_id
        JOIN workers w ON we.worker_id = w.worker_id
        LEFT JOIN operations op ON we.barcode_data = op.operation_code
        LEFT JOIN sewing_machines sm ON we.machine_id = sm.machine_id
        WHERE w.worker_name = %s
          AND ps.measure_time_start >= %s
          AND ps.measure_time_start < %s
          AND we.event_type_id IN (3, 5)
          AND we.event_stop_time IS NOT NULL
        """
        # oo3: SQL для агрегированных данных (не используется для всплесков)
    else:
        # Детальный запрос для дня
        query = """
        SELECT 
            ps.measure_time_start,
            ps.measure_time_stop,
            ps.current_value_mean,
            we.barcode_data AS operation_code,
            op.operation_name AS operation_name,
            we.event_start_time,
            we.event_stop_time,
            sm.machine_number,
            sm.machine_name
        FROM power_sensor_data ps
        JOIN worker_events we ON ps.event_id = we.event_id
        JOIN workers w ON we.worker_id = w.worker_id
        LEFT JOIN operations op ON we.barcode_data = op.operation_code
        LEFT JOIN sewing_machines sm ON we.machine_id = sm.machine_id
        WHERE w.worker_name = %s
          AND ps.measure_time_start >= %s
          AND ps.measure_time_start < %s
          AND we.event_type_id IN (3, 5)
          AND we.event_stop_time IS NOT NULL
          AND ps.measure_time_stop IS NOT NULL
        """
        # oo4: SQL для событий measure_time_start/stop/current_value_mean

    # --- 1.  Достаём закрытые маршрутки (розовые полосы) --------------------
    cursor.execute("""
        SELECT we.event_start_time  AS route_start,
               we.event_stop_time   AS route_end,
               rs.route_name
        FROM worker_events we
        JOIN route_sheets rs ON we.barcode_data = rs.route_code
        WHERE we.worker_id = (SELECT worker_id FROM workers WHERE worker_name = %s)
          AND we.event_type_id = 4                      
          AND we.event_start_time BETWEEN %s AND %s
        ORDER BY route_start
    """, (worker, time_start, time_end))
    routes_rows = cursor.fetchall()

    # --- 2.  Основной запрос за точками тока и операциями (ваш прежний) ------
    params = [worker, time_start, time_end]

    if route:
        query += " AND op.operation_code LIKE CONCAT('%', %s, '%')"
        params.append(route)

    if machine:
        query += " AND sm.machine_number = %s"
        params.append(machine)

    # Добавляем сортировку и группировку
    if period in ['week', 'month']:
        query += " GROUP BY DATE(ps.measure_time_start), HOUR(ps.measure_time_start)"
        query += " ORDER BY day, hour"
    else:
        query += " ORDER BY ps.measure_time_start"

    print(f"DEBUG: SQL-запрос: {query}")
    print(f"DEBUG: Параметры: {params}")

    try:
        cursor.execute(query, params)
        rows = cursor.fetchall()

        print(f"DEBUG: Получено строк: {len(rows)}")

        points = []
        overlays = []

        if not rows:
            print("DEBUG: Нет данных, удовлетворяющих условиям")
            return jsonify({"points": [], "overlays": []})

        # Обрабатываем результаты в зависимости от типа запроса
        if period in ['week', 'month']:
            # Обработка агрегированных данных
            # oo5: Формирование points для агрегированных данных
            for row in rows:
                day, hour, avg_current, max_current, min_current, operations, machine_number, machine_name = row

                # Создаем дату-время для точки на графике
                point_time = datetime.combine(day, datetime.min.time()) + timedelta(hours=hour)

                points.append({
                    "x": point_time.isoformat(),
                    "y": float(avg_current) if avg_current is not None else 0,
                    "max": float(max_current) if max_current is not None else 0,
                    "min": float(min_current) if min_current is not None else 0,
                    "operations": operations
                })
        else:
            # Обработка детальных данных
            # oo6: Формирование points для событий (measure_time_start/stop/current_value_mean)
            seen_overlays = set()
            for row in rows:
                ts_start, ts_stop, mean, op_code, op_name, event_start, event_stop, machine_number, machine_name = row

                # Добавляем точку с полными данными для событий
                points.append({
                    "measure_time_start": ts_start.isoformat() if hasattr(ts_start, 'isoformat') else str(ts_start),
                    "measure_time_stop": ts_stop.isoformat() if hasattr(ts_stop, 'isoformat') else str(ts_stop),
                    "current_value_mean": float(mean) if mean is not None else 0,
                    "x": ts_start.isoformat() if hasattr(ts_start, 'isoformat') else str(ts_start),  # для совместимости
                    "y": float(mean) if mean is not None else 0  # для совместимости
                })

                if event_start and event_stop:
                    key = (str(event_start), str(event_stop), op_name or op_code or "Неизвестная операция")
                    if key not in seen_overlays:
                        overlays.append({
                            "start": event_start.isoformat() if hasattr(event_start, 'isoformat') else str(event_start),
                            "end": event_stop.isoformat() if hasattr(event_stop, 'isoformat') else str(event_stop),
                            "operation": op_name or op_code or "Неизвестная операция"
                        })
                        seen_overlays.add(key)

        print(f"DEBUG: Обработано точек: {len(points)}, промежутков: {len(overlays)}")
        if points:
            print(f"DEBUG: Первая точка: {points[0]}")
        if overlays:
            print(f"DEBUG: Первый промежуток: {overlays[0]}")

        conn.close()

        # Для агрегированных данных возвращаем дополнительную информацию
        def to_iso(val):
            return val.isoformat() if hasattr(val, 'isoformat') else str(val)

        return jsonify({
            "points": points,
            "overlays": overlays,
            "routes": [
                {
                    "route_start": to_iso(r[0]),
                    "route_end": to_iso(r[1]),
                    "route_name": r[2]
                } for r in routes_rows
            ],
            "aggregated": period in ['week', 'month'],
            "period": period
        })

    except Exception as e:
        print(f"ERROR: Ошибка выполнения запроса: {e}")
        conn.close()
        return jsonify({"error": str(e)}), 500
### oop1: конец API для выдачи графика тока

if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)
