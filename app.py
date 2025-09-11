from flask import Flask, render_template, jsonify, request
import mysql.connector
from mysql.connector import Error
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
    machines_data = cursor.fetchall()
    print("🔍 DEBUG: Получены машинки:", machines_data)  # ← Это выведет в терминал

    # Теперь формируем отображаемый текст только если данные есть
    machines = []
    for mid, num, name in machines_data:
        if num and name:  # Убедимся, что оба поля не NULL
            machines.append(f"{num} ({name})")
        elif num:  # Если только номер
            machines.append(num)
        elif name:  # Если только модель
            machines.append(name)
        else:
            machines.append("Неизвестная машина")
    conn.close()

    return render_template('index.html', workers=workers, routes=routes, machines=machines)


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


if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)
