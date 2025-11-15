import mysql.connector
from mysql.connector import Error
# ==============================
# 1. Функция: Создание подключения
# ==============================
# Запуск БД в cmd
# mysql -u root -p
def create_connection():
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

# ==============================
# 2. Функция: Выполнение запроса
# ==============================
def execute_query(connection, query):
    """Выполняет SQL-запрос и возвращает список кортежей с данными"""
    try:
        cursor = connection.cursor()
        cursor.execute(query)
        result = cursor.fetchall()
        column_names = [desc[0] for desc in cursor.description]  # Названия столбцов
        cursor.close()
        return column_names, result
    except Error as e:
        print("❌ Ошибка выполнения запроса:", e)
        return None, None

# ==============================
# 3. Функция: Вывод результата красиво
# ==============================
def print_results(column_names, rows):
    """Красиво выводит результат в консоль"""
    if not rows:
        print("📭 Нет данных для отображения")
        return

    # Определяем ширину столбцов
    col_widths = [len(name) for name in column_names]
    for row in rows:
        for i, cell in enumerate(row):
            cell_str = str(cell) if cell is not None else "—"
            col_widths[i] = max(col_widths[i], len(cell_str))

    # Печатаем заголовок
    header = " | ".join(name.ljust(col_widths[i]) for i, name in enumerate(column_names))
    separator = "-+-".join("-" * col_widths[i] for i in range(len(column_names)))
    print("\n" + header)
    print(separator)

    # Печатаем строки
    for row in rows:
        formatted_row = []
        for i, cell in enumerate(row):
            cell_str = str(cell) if cell is not None else "—"
            # Если это datetime — форматируем
            if hasattr(cell, 'strftime'):
                cell_str = cell.strftime("%Y-%m-%d %H:%M:%S")
            formatted_row.append(cell_str.ljust(col_widths[i]))
        print(" | ".join(formatted_row))

    print(f"\n📊 Всего строк: {len(rows)}")

# ==============================
# 4. Главная функция
# ==============================
def main():
    # Подключаемся к БД
    connection = create_connection()
    if not connection:
        print("⛔ Не удалось подключиться к базе данных")
        return

    try:
        # Выполняем запрос
        # #oldDB - OLD LOGIC: LEFT JOIN operations op ON we.barcode_data = op.operation_code
        query = """
        SELECT 
            w.worker_name,
            we.event_start_time AS start_time,
            we.event_stop_time AS stop_time,
            TIMESTAMPDIFF(SECOND, we.event_start_time, we.event_stop_time) AS duration_seconds,
            op.operation_name,
            rs.route_name
        FROM worker_events we
        JOIN workers w ON we.worker_id = w.worker_id
        JOIN event_types et ON we.event_type_id = et.event_type_id
        LEFT JOIN operation_link_route olr ON we.operation_link_route_id = olr.link_id
        LEFT JOIN operations op ON olr.operation_id = op.operation_id
        LEFT JOIN route_sheets rs ON olr.route_id = rs.route_id
        WHERE we.event_type_id = 5  -- только "закончил операцию" (уже обновлённые записи)
          AND we.event_stop_time IS NOT NULL
        ORDER BY we.event_start_time DESC
        LIMIT 5000
        """
        columns, data = execute_query(connection, query)

        if columns is not None and data is not None:
            print_results(columns, data)
        else:
            print("⛔ Ошибка при выполнении запроса")

    finally:
        # Закрываем соединение
        if connection.is_connected():
            connection.close()
            print("\n🔌 Соединение с MySQL закрыто.")

# ==============================
# Запуск программы
# ==============================
if __name__ == "__main__":
    main()

