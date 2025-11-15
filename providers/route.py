# providers/route.py
from providers.base import DataProvider
from app.db import get_db_connection
from app.db_constants import END_ROUTE, END_OP, AUTH, LEFT, BROKEN
from datetime import datetime, timedelta
from mysql.connector.cursor import MySQLCursorDict

class RouteProvider(DataProvider):
    def get_dto(self, route_name: str, period: str) -> dict:
        conn = get_db_connection()
        cur = conn.cursor(cursor_class=MySQLCursorDict)

        # 1. последний активный день маршрутки
        # #oldDB JOIN route_sheets rs ON we.barcode_data = rs.route_code
        last_active = self._last_active_day("""
            SELECT MAX(we.event_stop_time)
            FROM worker_events we
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            WHERE rs.route_name = %s
              AND we.event_type_id = %s
              AND we.barcode_data LIKE 'M.%'
        """, (route_name, END_ROUTE()))
        time_start, time_end = self._active_time_window(period, last_active)

        # 2. все проходы маршрутки в периоде
        # #oldDB JOIN route_sheets rs ON we.barcode_data = rs.route_code
        cur.execute("""
            SELECT we.event_id,
                   we.event_start_time,
                   we.event_stop_time,
                   we.worker_id,
                   w.worker_name
            FROM worker_events we
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE rs.route_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.barcode_data LIKE 'M.%'
            ORDER BY we.event_start_time
        """, (route_name, time_start, time_end, END_ROUTE()))
        route_passes = cur.fetchall()

        # 3. если маршруток нет — возвращаем пустое DTO
        if not route_passes:
            conn.close()
            return {
                "mode": "route",
                "period": period,
                "timeStart": time_start.isoformat(),
                "timeEnd": time_end.isoformat(),
                "current": [],
                "layers": {},
                "stats": {
                    'Выполнено маршруток': 0,
                    'Среднее время маршрутки (мин)': '0.0',
                    'Средние часы тока на 1 маршрутку': '0.00'
                }
            }

        # 4. собираем слои по всем проходам
        current, operations, routes, breaks, failures = [], [], [], [], []

        for pass_ in route_passes:
            p_start = pass_['event_start_time']
            p_end   = pass_['event_stop_time']
            worker_id   = pass_['worker_id']
            worker_name = pass_['worker_name']

            # 4.1 ток
            cur.execute("""
                SELECT ps.measure_time_start AS tStart,
                       ps.measure_time_stop  AS tEnd,
                       ps.current_value_mean AS value
                FROM power_sensor_data ps
                JOIN worker_events we ON ps.event_id = we.event_id
                WHERE we.worker_id = %s
                  AND ps.measure_time_start >= %s
                  AND ps.measure_time_stop  <= %s
                  AND we.event_stop_time IS NOT NULL
            """, (worker_id, p_start, p_end))
            current.extend([{
                "tStart": r['tStart'].isoformat(),
                "tEnd":   r['tEnd'].isoformat(),
                "value":  float(r['value'])
            } for r in cur.fetchall()])

            # 4.2 операции
            # #oldDB LEFT JOIN operations op ON we.barcode_data = op.operation_code
            cur.execute("""
                SELECT we.event_start_time AS tStart,
                       we.event_stop_time  AS tEnd,
                       op.operation_name   AS label
                FROM worker_events we
                LEFT JOIN operation_link_route olr ON we.operation_link_route_id = olr.link_id
                LEFT JOIN operations op ON olr.operation_id = op.operation_id
                WHERE we.worker_id = %s
                  AND we.event_start_time >= %s
                  AND we.event_stop_time  <= %s
                  AND we.event_type_id   = %s
                ORDER BY we.event_start_time
            """, (worker_id, p_start, p_end, END_OP()))
            operations.extend([{
                "tStart": r['tStart'].isoformat(),
                "tEnd":   r['tEnd'].isoformat(),
                "label":  r['label'] or "Операция"
            } for r in cur.fetchall()])

            # 4.3 маршрутка
            routes.append({
                "tStart": p_start.isoformat(),
                "tEnd":   p_end.isoformat(),
                "label":  f"{route_name} ({worker_name})"
            })

            # 4.4 перерывы
            cur.execute("""
                SELECT we.event_start_time AS tStart,
                       we.event_stop_time  AS tEnd
                FROM worker_events we
                WHERE we.worker_id = %s
                  AND we.event_start_time >= %s
                  AND we.event_stop_time  <= %s
                  AND we.event_type_id   = %s
                  AND we.event_stop_time IS NOT NULL
            """, (worker_id, p_start, p_end, LEFT()))
            breaks.extend([{
                "tStart": r['tStart'].isoformat(),
                "tEnd":   r['tEnd'].isoformat(),
                "label":  "Отошёл"
            } for r in cur.fetchall()])

            # 4.5 неисправности
            cur.execute("""
                SELECT we.event_start_time AS tStart,
                       we.event_stop_time  AS tEnd,
                       sm.machine_number,
                       sm.machine_name
                FROM worker_events we
                LEFT JOIN sewing_machines sm ON we.machine_id = sm.machine_id
                WHERE we.worker_id = %s
                  AND we.event_start_time >= %s
                  AND we.event_stop_time  <= %s
                  AND we.event_type_id   = %s
            """, (worker_id, p_start, p_end, BROKEN()))
            failures.extend([{
                "tStart": r['tStart'].isoformat(),
                "tEnd":   (r['tStart'] + timedelta(seconds=5)).isoformat(),
                "label":  f"Неисправность {r['machine_number'] or ''} ({r['machine_name'] or ''})".strip()
            } for r in cur.fetchall()])

        # 5. агрегатная статистика (после цикла)
        # #oldDB JOIN route_sheets rs ON we.barcode_data = rs.route_code
        cur.execute("""
            SELECT COUNT(*) AS cnt,
                   AVG(TIMESTAMPDIFF(SECOND, we.event_start_time, we.event_stop_time))/60 AS avg_min
            FROM worker_events we
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            WHERE rs.route_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.event_stop_time IS NOT NULL
              AND we.barcode_data LIKE 'M.%'
        """, (route_name, time_start, time_end, END_ROUTE()))
        stat_row = cur.fetchone()
        cnt     = stat_row['cnt'] if stat_row else 0
        avg_min = float(stat_row['avg_min'] or 0)

        hours = self._total_sensor_time(cur,
            "SUBSTRING_INDEX(we.barcode_data, '.', -1) = (SELECT route_code FROM route_sheets WHERE route_name = %s) "
            "AND ps.measure_time_start BETWEEN %s AND %s "
            "AND we.barcode_data LIKE 'M.%'",
            (route_name, time_start, time_end))
        avg_hours = hours / (cnt or 1)

        # 6. единый dto
        dto = {
            "mode": "route",
            "period": period,
            "timeStart": time_start.isoformat(),
            "timeEnd": time_end.isoformat(),
            "current": current,
            "layers": {
                "operations": operations,
                "routes": routes,
                "break": breaks,
                "failures": failures
            },
            "stats": {
                'Выполнено маршруток': cnt,
                'Среднее время маршрутки (мин)': f'{avg_min:.1f}',
                'Средние часы тока на 1 маршрутку': f'{avg_hours:.2f}'
            }
        }

        conn.close()
        return dto