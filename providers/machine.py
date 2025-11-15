# providers/machine.py
from providers.base import DataProvider
from app.db import get_db_connection
from app.db_constants import END_ROUTE, END_OP, AUTH, LEFT, BROKEN
from datetime import datetime, timedelta
from mysql.connector.cursor import MySQLCursorDict

class MachineProvider(DataProvider):
    def get_dto(self, machine_number: str, period: str) -> dict:
        conn = get_db_connection()
        cur  = conn.cursor(cursor_class=MySQLCursorDict)

        # 1. последний день, когда машина была активна (event_type_id = 5 или 4)
        last_active = self._last_active_day("""
            SELECT MAX(ps.measure_time_start)
            FROM power_sensor_data ps
            JOIN worker_events we ON ps.event_id = we.event_id
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE sm.machine_number = %s
        """, (machine_number,))

        time_start, time_end = self._active_time_window(period, last_active)

        # 2. токовые отрезки
        cur.execute("""
            SELECT DISTINCT ps.measure_time_start as tStart,
                    ps.measure_time_stop as tEnd, 
                    ps.current_value_mean as value
            FROM power_sensor_data ps
            JOIN worker_events we ON ps.event_id = we.event_id
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE sm.machine_number = %s
              AND ps.measure_time_start BETWEEN %s AND %s
              AND we.event_stop_time IS NOT NULL
            ORDER BY ps.measure_time_start
        """, (machine_number, time_start, time_end))
        current = [{"tStart": r['tStart'].isoformat(), "tEnd": r['tEnd'].isoformat(), "value": float(r['value'])} for r in cur.fetchall()]

        # 3. завершённые операции (5) - НОВАЯ ЛОГИКА через operation_link_route
        # #oldDB - OLD LOGIC: LEFT JOIN operations op ON we.barcode_data = op.operation_code
        cur.execute("""
            SELECT we.event_start_time as tStart, 
                    we.event_stop_time as tEnd, 
                    op.operation_name as label
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            LEFT JOIN operation_link_route olr ON we.operation_link_route_id = olr.link_id
            LEFT JOIN operations op ON olr.operation_id = op.operation_id
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE sm.machine_number = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
            ORDER BY we.event_start_time
        """, (machine_number, time_start, time_end, END_OP()))
        operations = [
            {
                "tStart": r['tStart'].isoformat(),
                "tEnd": r['tEnd'].isoformat(),
                "label": f"{r['label'] or 'Операция'}"
            } 
            for r in cur.fetchall()
        ]

        # 4. завершённые маршрутки (4) - НОВАЯ ЛОГИКА: barcode_data содержит M.XXXXX, route_code содержит XXXXX
        # #oldDB - OLD LOGIC: JOIN route_sheets rs ON we.barcode_data = rs.route_code
        cur.execute("""
            SELECT we.event_start_time as tStart, 
                    we.event_stop_time as tEnd,
                    rs.route_name as label
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            WHERE sm.machine_number = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.barcode_data LIKE 'M.%'
            ORDER BY we.event_start_time
        """, (machine_number, time_start, time_end, END_ROUTE()))
        routes = [{"tStart": r['tStart'].isoformat(), "tEnd": r['tEnd'].isoformat(), "label": r['label']} for r in cur.fetchall()]

        # 5. авторизация (1)
        cur.execute("""
            SELECT  we.event_start_time as tStart, 
                    we.event_stop_time as tEnd,
                    w.worker_name as worker
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE sm.machine_number = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.event_stop_time IS NOT NULL
        """, (machine_number, time_start, time_end, AUTH()))
        auth = [{
                "tStart": r['tStart'].isoformat(),
                "tEnd": r['tEnd'].isoformat(),
                "label":  f"Авторизовался {r['worker']}"}
              for r in cur.fetchall()]

        # 6. перерывы (7)
        cur.execute("""
            SELECT we.event_start_time as tStart, 
                    we.event_stop_time as tEnd
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE sm.machine_number = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.event_stop_time IS NOT NULL
        """, (machine_number, time_start, time_end, LEFT()))
        breaks = [{"tStart": r['tStart'].isoformat(), "tEnd": r['tEnd'].isoformat(), "label": "Отошёл"} for r in cur.fetchall()]

        # 7. неисправности (6)
        cur.execute("""
            SELECT we.event_start_time, sm.machine_name, sm.machine_number
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE sm.machine_number = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
        """, (machine_number, time_start, time_end, BROKEN()))
        failures = [
            {
                "tStart": r['event_start_time'].isoformat(),
                "tEnd":   (r['event_start_time'] + timedelta(seconds=5)).isoformat(),
                "label":  f"Неисправность {r['machine_number'] or ''} ({r['machine_name'] or ''})".strip()
            }
            for r in cur.fetchall()
        ]
        dto = {
            "mode": "machine",
            "period": period,
            "timeStart": time_start.isoformat(),
            "timeEnd": time_end.isoformat(),
            "current": current,
            "layers": {
                "operations": operations,
                "routes": routes,
                "auth": auth,
                "break": breaks,
                "failures": failures
            }
        }
        # ========== текстовая статистика ==========
        # 1. закрытые маршрутки - НОВАЯ ЛОГИКА
        # #oldDB - OLD LOGIC: JOIN route_sheets rs ON we.barcode_data = rs.route_code
        cur.execute("""
            SELECT COUNT(DISTINCT we.barcode_data) AS cnt
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            WHERE sm.machine_number = %s
            AND we.event_start_time BETWEEN %s AND %s
            AND we.event_type_id = %s
            AND we.event_stop_time IS NOT NULL
        """, (machine_number, time_start, time_end, END_ROUTE()))
        routes_closed = cur.fetchone()['cnt'] or 0

        # 2. закрытые операции
        cur.execute("""
            SELECT COUNT(*) AS cnt
            FROM worker_events we
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE sm.machine_number = %s
            AND we.event_start_time BETWEEN %s AND %s
            AND we.event_type_id = %s
            AND we.event_stop_time IS NOT NULL
        """, (machine_number, time_start, time_end, END_OP()))
        ops_closed = cur.fetchone()['cnt'] or 0

        # 3. суммарные часы тока
        hours = self._total_sensor_time(cur,
            "we.machine_id = (SELECT machine_id FROM sewing_machines WHERE machine_number = %s) "
            "AND ps.measure_time_start BETWEEN %s AND %s",
            (machine_number, time_start, time_end))

        # 4. упаковываем stats
        dto['stats'] = {
            'Закрытых маршруток': routes_closed,
            'Закрытых операций':  ops_closed,
            'Часов работы (по току)': f'{hours:.2f}'
        }
        # ==========================================
        conn.close()
        return dto
        # return {
        #     "mode": "machine",
        #     "period": period,
        #     "timeStart": time_start.isoformat(),
        #     "timeEnd": time_end.isoformat(),
        #     "current": current,
        #     "layers": {
        #         "operations": operations,
        #         "routes": routes,
        #         "auth": auth,
        #         "break": breaks,
        #         "failures": failures
        #     }
        # }