# providers/worker.py
from providers.base import DataProvider
from app.db import get_db_connection
from app.db_constants import AUTH, END_OP, END_ROUTE, LEFT, BROKEN
from datetime import datetime, timedelta
from mysql.connector.cursor import MySQLCursorDict

class WorkerProvider(DataProvider):
    def get_dto(self, worker_name: str, period: str) -> dict:
        conn = get_db_connection()
        cur  = conn.cursor(cursor_class=MySQLCursorDict)

        # ---------- 1. последний рабочий день ----------
        last_active = self._last_active_day("""
            SELECT MAX(ps.measure_time_start)
            FROM power_sensor_data ps
            JOIN worker_events we ON ps.event_id = we.event_id
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE w.worker_name = %s
        """, (worker_name,))

        time_start, time_end = self._active_time_window(period, last_active)

        # 2. токовые отрезки
        cur.execute("""
            SELECT measure_time_start AS tStart,
            measure_time_stop AS tEnd,
            current_value_mean AS value
            FROM power_sensor_data ps
            JOIN worker_events we ON ps.event_id = we.event_id
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE w.worker_name = %s
              AND ps.measure_time_start >= %s
              AND ps.measure_time_start < %s
              AND we.event_stop_time IS NOT NULL
            ORDER BY ps.measure_time_start
        """, (worker_name, time_start, time_end))
        # # ←←← ВСТАВЛЯЕМ ОТЛАДКУ
        # print("COLUMNS:", [desc[0] for desc in cur.description])
        # print("FIRST ROW:", cur.fetchone())
        # # ←←← ВСТАВЛЯЕМ ОТЛАДКУ
        current = [{"tStart": r['tStart'].isoformat(),
            "tEnd":   r['tEnd'].isoformat(),
            "value":  float(r['value'])} for r in cur.fetchall()]

        # 3. завершённые операции (за ВСЁ время) - НОВАЯ ЛОГИКА через operation_link_route
        # #oldDB - OLD LOGIC: LEFT JOIN operations op ON we.barcode_data = op.operation_code
        cur.execute("""
            SELECT we.event_start_time, we.event_stop_time, op.operation_name
            FROM worker_events we
            JOIN workers w ON we.worker_id = w.worker_id
            LEFT JOIN operation_link_route olr ON we.operation_link_route_id = olr.link_id
            LEFT JOIN operations op ON olr.operation_id = op.operation_id
            WHERE w.worker_name = %s
            AND we.event_type_id = %s
            ORDER BY we.event_start_time
        """, (worker_name, END_OP()))
        operations = [{"tStart": r['event_start_time'].isoformat(), "tEnd": r['event_stop_time'].isoformat(), "label": r['operation_name'] or "Операция"} for r in cur.fetchall()]
        # # ←←← ВСТАВЛЯЕМ ОТЛАДКУ
        # print("Start debug")
        # print("""
        #     SELECT we.event_start_time, we.event_stop_time, op.operation_name
        #     FROM worker_events we
        #     JOIN workers w ON we.worker_id = w.worker_id
        #     LEFT JOIN operations op ON we.barcode_data = op.operation_code
        #     WHERE w.worker_name = %s
        #     AND we.event_type_id = %s
        #     ORDER BY we.event_start_time
        # """)
        # print("params:")
        # print(worker_name, END_OP())
        # print("OUPTUt:", operations)
        # # ←←← ВСТАВЛЯЕМ ОТЛАДКУ
        # 4. завершенные маршрутки - НОВАЯ ЛОГИКА: barcode_data содержит M.XXXXX, route_code содержит XXXXX  
        # #oldDB - OLD LOGIC: JOIN route_sheets rs ON we.barcode_data = rs.route_code
        cur.execute("""
            SELECT we.event_start_time, we.event_stop_time, rs.route_name
            FROM worker_events we
            JOIN workers w ON we.worker_id = w.worker_id
            JOIN route_sheets rs ON SUBSTRING_INDEX(we.barcode_data, '.', -1) = rs.route_code
            WHERE w.worker_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
            ORDER BY we.event_start_time
        """, (worker_name, time_start, time_end, END_ROUTE()))
        routes = [{"tStart": r['event_start_time'].isoformat(), "tEnd": r['event_stop_time'].isoformat(), "label": r['route_name']} for r in cur.fetchall()]

        # ---------- 5. авторизация ----------
        cur.execute("""
            SELECT we.event_start_time, we.event_stop_time
            FROM worker_events we
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE w.worker_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.event_stop_time IS NOT NULL
            ORDER BY we.event_start_time
        """, (worker_name, time_start, time_end, AUTH()))
        auth = [{"tStart": r['event_start_time'].isoformat(), "tEnd": r['event_stop_time'].isoformat(), "label": "Авторизовался"} for r in cur.fetchall()]

        # 6. перерывы (event_type_id = 2)
        cur.execute("""
            SELECT we.event_start_time, we.event_stop_time
            FROM worker_events we
            JOIN workers w ON we.worker_id = w.worker_id
            WHERE w.worker_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
              AND we.event_stop_time IS NOT NULL
            ORDER BY we.event_start_time
        """, (worker_name, time_start, time_end, LEFT()))
        breaks = [{"tStart": r['event_start_time'].isoformat(), "tEnd": r['event_stop_time'].isoformat(), "label": "Отошёл"} for r in cur.fetchall()]

        # 7. неисправности (event_type_id = 6)
        cur.execute("""
            SELECT we.event_start_time, sm.machine_number, sm.machine_name
            FROM worker_events we
            JOIN workers w ON we.worker_id = w.worker_id
            JOIN sewing_machines sm ON we.machine_id = sm.machine_id
            WHERE w.worker_name = %s
              AND we.event_start_time BETWEEN %s AND %s
              AND we.event_type_id = %s
            ORDER BY we.event_start_time
        """, (worker_name, time_start, time_end, BROKEN()))
        failures = [
            {
                "tStart": r['event_start_time'].isoformat(),
                "tEnd":   (r['event_start_time'] + timedelta(seconds=5)).isoformat(),
                "label":  f"Неисправность {r['machine_number'] or ''} ({r['machine_name'] or ''})".strip()
            }
            for r in cur.fetchall()
        ]
        # ⬇️  ⬇️  СОЗДАЁМ dto  ⬇️  ⬇️
        dto = {
            "mode": "worker",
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
            # --- текстовая статистика ---
        # #oldDB COUNT(DISTINCT we.barcode_data) для маршрутов
        cur.execute("""
            SELECT COUNT(DISTINCT SUBSTRING_INDEX(we.barcode_data, '.', -1)) AS cnt
            FROM worker_events we
            JOIN workers w ON we.worker_id=w.worker_id
            WHERE w.worker_name=%s AND we.event_start_time BETWEEN %s AND %s
            AND we.event_type_id=%s AND we.event_stop_time IS NOT NULL
            AND we.barcode_data LIKE 'M.%'
        """, (worker_name, time_start, time_end, END_ROUTE()))
        # routes_closed = cur.fetchone()[0]
        row = cur.fetchone()
        routes_closed = row['cnt'] if row else 0   

        cur.execute("""
            SELECT COUNT(*) AS cnt
            FROM worker_events we
            JOIN workers w ON we.worker_id=w.worker_id
            LEFT JOIN operation_link_route olr ON we.operation_link_route_id = olr.link_id
            LEFT JOIN operations op ON olr.operation_id = op.operation_id
            WHERE w.worker_name=%s AND we.event_start_time BETWEEN %s AND %s
            AND we.event_type_id=%s AND we.event_stop_time IS NOT NULL
            AND op.operation_id IS NOT NULL
        """, (worker_name, time_start, time_end, END_OP()))
        # ops_closed = cur.fetchone()[0]
        row = cur.fetchone()
        ops_closed = row['cnt'] if row else 0  

        # hours = self._total_sensor_time(cur,
        #     "w.worker_name=%s AND ps.measure_time_start BETWEEN %s AND %s",
        #     (worker_name, time_start, time_end))
        hours = self._total_sensor_time(cur,
                "we.worker_id IN (SELECT worker_id FROM workers WHERE worker_name=%s) "
                "AND ps.measure_time_start BETWEEN %s AND %s",
                (worker_name, time_start, time_end))

        dto['stats']={
            'Закрытых маршруток': routes_closed,
            'Закрытых операций': ops_closed,
            'Часов за машинкой': f'{hours:.2f}'
        }
        # ⬇️  ⬇️  ОТЛАДКА ПОСЛЕ dto  ⬇️  ⬇️
        print("CURRENT 3:", dto['current'][:3])
        print("FAILURES 3:", dto['layers']['failures'][:3])
        conn.close()
        # return {
        #     "mode": "worker",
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
        return dto 