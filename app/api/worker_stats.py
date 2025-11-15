# -*- coding: utf-8 -*-
"""
API endpoint для получения статистики работника за период
Возвращает временные метрики: авторизация, маршрутки, операции, активность тока
"""

from flask import Blueprint, request, jsonify
from datetime import datetime, timedelta
from ..db import get_db_connection
from ..db_constants import AUTH, LEFT, START_ROUTE, END_ROUTE, START_OP, END_OP, TBL_AUTH, TBL_ROUTES, TBL_OPERATIONS, TBL_CURRENTS
from mysql.connector.cursor import MySQLCursorDict

worker_stats_bp = Blueprint('worker_stats', __name__)


def get_period_dates(period):
    """
    Возвращает (start_date, end_date) для периода
    period: 'day', 'week', 'month'
    """
    now = datetime.now()
    
    if period == 'day':
        start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        end = start + timedelta(days=1)
    elif period == 'week':
        # Начало недели (понедельник)
        start = now - timedelta(days=now.weekday())
        start = start.replace(hour=0, minute=0, second=0, microsecond=0)
        end = start + timedelta(days=7)
    elif period == 'month':
        # Начало месяца
        start = now.replace(day=1, hour=0, minute=0, second=0, microsecond=0)
        # Конец месяца
        if now.month == 12:
            end = start.replace(year=start.year + 1, month=1)
        else:
            end = start.replace(month=start.month + 1)
    else:
        # По умолчанию - день
        start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        end = start + timedelta(days=1)
    
    return start, end


def calculate_auth_time(worker_id, start_date, end_date):
    """
    Рассчитывает общее время авторизации работника за период
    Возвращает время в секундах
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    
    query = f"""
        SELECT t_start, t_end
        FROM {TBL_AUTH}
        WHERE worker_id = %s
          AND t_start >= %s
          AND t_end <= %s
        ORDER BY t_start
    """
    
    cursor.execute(query, (worker_id, start_date, end_date))
    rows = cursor.fetchall()
    cursor.close()
    conn.close()
    
    total_seconds = 0
    for row in rows:
        t_start, t_end = row
        if t_start and t_end:
            delta = (t_end - t_start).total_seconds()
            total_seconds += delta
    
    return total_seconds


def calculate_routes_time(worker_id, start_date, end_date):
    """
    Рассчитывает общее время на маршрутках за период
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    
    query = f"""
        SELECT t_start, t_end
        FROM {TBL_ROUTES}
        WHERE worker_id = %s
          AND t_start >= %s
          AND t_end <= %s
        ORDER BY t_start
    """
    
    cursor.execute(query, (worker_id, start_date, end_date))
    rows = cursor.fetchall()
    cursor.close()
    conn.close()
    
    total_seconds = 0
    for row in rows:
        t_start, t_end = row
        if t_start and t_end:
            delta = (t_end - t_start).total_seconds()
            total_seconds += delta
    
    return total_seconds


def calculate_operations_time(worker_id, start_date, end_date):
    """
    Рассчитывает общее время на операциях за период
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    
    query = f"""
        SELECT t_start, t_end
        FROM {TBL_OPERATIONS}
        WHERE worker_id = %s
          AND t_start >= %s
          AND t_end <= %s
        ORDER BY t_start
    """
    
    cursor.execute(query, (worker_id, start_date, end_date))
    rows = cursor.fetchall()
    cursor.close()
    conn.close()
    
    total_seconds = 0
    for row in rows:
        t_start, t_end = row
        if t_start and t_end:
            delta = (t_end - t_start).total_seconds()
            total_seconds += delta
    
    return total_seconds


def calculate_current_activity_time(worker_id, start_date, end_date):
    """
    Рассчитывает общее время активности тока за период
    (когда ток > 0)
    """
    conn = get_db_connection()
    cursor = conn.cursor()
    
    query = f"""
        SELECT t_start, t_end
        FROM {TBL_CURRENTS}
        WHERE worker_id = %s
          AND t_start >= %s
          AND t_end <= %s
          AND value > 0
        ORDER BY t_start
    """
    
    cursor.execute(query, (worker_id, start_date, end_date))
    rows = cursor.fetchall()
    cursor.close()
    conn.close()
    
    total_seconds = 0
    for row in rows:
        t_start, t_end = row
        if t_start and t_end:
            delta = (t_end - t_start).total_seconds()
            total_seconds += delta
    
    return total_seconds


@worker_stats_bp.route('/api/worker/stats', methods=['GET'])
def get_worker_stats():
    """
    GET /api/worker/stats?worker_id=XXX&period=day|week|month
    
    Возвращает:
    {
        "worker_id": "Иванов И.И.",
        "period": "day",
        "start_date": "2025-10-18T00:00:00",
        "end_date": "2025-10-19T00:00:00",
        "stats": {
            "auth_time": 28800,      // секунды
            "routes_time": 14400,
            "operations_time": 10800,
            "current_activity_time": 7200
        },
        "stats_hours": {            // для удобства - в часах
            "auth_time": 8.0,
            "routes_time": 4.0,
            "operations_time": 3.0,
            "current_activity_time": 2.0
        }
    }
    """
    worker_id = request.args.get('worker_id')
    period = request.args.get('period', 'day')  # day, week, month
    
    if not worker_id:
        return jsonify({'error': 'worker_id parameter is required'}), 400
    
    try:
        start_date, end_date = get_period_dates(period)
        
        # Рассчитываем метрики
        auth_time = calculate_auth_time(worker_id, start_date, end_date)
        routes_time = calculate_routes_time(worker_id, start_date, end_date)
        operations_time = calculate_operations_time(worker_id, start_date, end_date)
        current_activity_time = calculate_current_activity_time(worker_id, start_date, end_date)
        
        result = {
            'worker_id': worker_id,
            'period': period,
            'start_date': start_date.isoformat(),
            'end_date': end_date.isoformat(),
            'stats': {
                'auth_time': auth_time,
                'routes_time': routes_time,
                'operations_time': operations_time,
                'current_activity_time': current_activity_time
            },
            'stats_hours': {
                'auth_time': round(auth_time / 3600, 2),
                'routes_time': round(routes_time / 3600, 2),
                'operations_time': round(operations_time / 3600, 2),
                'current_activity_time': round(current_activity_time / 3600, 2)
            }
        }
        
        return jsonify(result)
    
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@worker_stats_bp.route('/api/workers/stats/batch', methods=['GET'])
def get_all_workers_stats():
    """
    GET /api/workers/stats/batch?period=day|week|month
    
    Возвращает статистику для ВСЕХ работников за период
    Полезно для сравнительной диаграммы
    """
    period = request.args.get('period', 'day')
    
    try:
        # Получаем список всех работников
        conn = get_db_connection()
        cursor = conn.cursor()
        cursor.execute(f"SELECT DISTINCT worker_id FROM {TBL_AUTH} WHERE worker_id IS NOT NULL ORDER BY worker_id")
        workers = [row[0] for row in cursor.fetchall()]
        cursor.close()
        conn.close()
        
        start_date, end_date = get_period_dates(period)
        
        results = []
        for worker_id in workers:
            auth_time = calculate_auth_time(worker_id, start_date, end_date)
            routes_time = calculate_routes_time(worker_id, start_date, end_date)
            operations_time = calculate_operations_time(worker_id, start_date, end_date)
            current_activity_time = calculate_current_activity_time(worker_id, start_date, end_date)
            
            results.append({
                'worker_id': worker_id,
                'stats': {
                    'auth_time': auth_time,
                    'routes_time': routes_time,
                    'operations_time': operations_time,
                    'current_activity_time': current_activity_time
                },
                'stats_hours': {
                    'auth_time': round(auth_time / 3600, 2),
                    'routes_time': round(routes_time / 3600, 2),
                    'operations_time': round(operations_time / 3600, 2),
                    'current_activity_time': round(current_activity_time / 3600, 2)
                }
            })
        
        return jsonify({
            'period': period,
            'start_date': start_date.isoformat(),
            'end_date': end_date.isoformat(),
            'workers': results
        })
    
    except Exception as e:
        return jsonify({'error': str(e)}), 500


@worker_stats_bp.route('/api/machine-chart', methods=['GET'])
def machine_chart():
    """
    Endpoint для диаграммы машин в формате Appsmith Chart widget
    Возвращает данные о времени работы швейных машин с последнего ТО, отсортированные по running_time
    
    Параметры:
    - selected_machine_id (опционально): ID выбранной машины для выделения
    
    Возвращает данные в формате Appsmith Chart widget:
    {
        "chartData": [
            {"x": "MCH-001", "y": 9102.0, "color": "#4ecdc4"},
            {"x": "MCH-002", "y": 8320.0, "color": "#4ecdc4"},
            {"x": "MCH-003", "y": 9786.0, "color": "#ff6b6b"}  // выбранная
        ],
        "title": "Время работы машин с последнего ТО",
        "xAxisLabel": "Номер машины",
        "yAxisLabel": "Время работы (часы)",
        "selectedMachineId": 3,
        "machines": [...] // детальная информация о машинах
    }
    """
    try:
        selected_machine_id = request.args.get('selected_machine_id', type=int)
        
        conn = get_db_connection()
        cur = conn.cursor(cursor_class=MySQLCursorDict)
        
        # Получаем все машины, отсортированные по времени работы с последнего ТО
        query = """
        SELECT 
            machine_id,
            machine_number,
            machine_name,
            running_time,
            last_tech_service
        FROM sewing_machines 
        ORDER BY running_time DESC
        """
        
        cur.execute(query)
        machines = cur.fetchall()
        conn.close()
        
        # Формируем данные для Chart widget
        chart_data = []
        machines_info = []
        
        for machine in machines:
            machine_number = machine['machine_number'] or f"MCH-{machine['machine_id']:03d}"
            running_time = float(machine['running_time'] or 0)
            is_selected = machine['machine_id'] == selected_machine_id if selected_machine_id else False
            
            # Данные для диаграммы в формате Appsmith
            chart_data.append({
                "x": machine_number,
                "y": running_time,
                "color": "#ff6b6b" if is_selected else "#4ecdc4"  # Красный для выбранной, бирюзовый для остальных
            })
            
            # Детальная информация о машинах
            machines_info.append({
                'machine_id': machine['machine_id'],
                'machine_number': machine_number,
                'machine_name': machine['machine_name'] or 'Unknown',
                'running_time': running_time,
                'last_tech_service': machine['last_tech_service'].isoformat() if machine['last_tech_service'] else None,
                'is_selected': is_selected
            })
        
        return jsonify({
            # Данные для Chart widget Appsmith
            'chartData': chart_data,
            'title': 'Время работы машин с последнего ТО',
            'xAxisLabel': 'Номер машины',
            'yAxisLabel': 'Время работы (часы)',
            
            # Дополнительная информация
            'selectedMachineId': selected_machine_id,
            'machines': machines_info,
            'totalMachines': len(machines_info)
        })
    
    except Exception as e:
        return jsonify({'error': str(e)}), 500
