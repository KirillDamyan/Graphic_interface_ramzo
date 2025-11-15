# db_constants.py
from .db import get_db_connection
from mysql.connector.cursor import MySQLCursorDict
class EventTypes:
    _mapping = None          # {"S.END_ROUTE": 4, "S.END_OP": 5, ...}

    @classmethod
    def _load(cls):
        """Читаем таблицу event_types 1 раз при первом обращении"""
        if cls._mapping is not None:
            return
        conn = get_db_connection()
        cur = conn.cursor(cursor_class=MySQLCursorDict)
        cur.execute("SELECT event_type_id, special_event_codes FROM event_types WHERE special_event_codes IS NOT NULL")
        cls._mapping = {row['special_event_codes']: row['event_type_id'] for row in cur.fetchall()}   # S.END_ROUTE -> 4
        conn.close()

    @classmethod
    def get(cls, code: str) -> int:
        """EventTypes.get('S.END_ROUTE') -> 4"""
        cls._load()
        return cls._mapping.get(code)

# удобные алиасы для импорта
END_ROUTE   = lambda: EventTypes.get('S.END_ROUTE')
END_OP      = lambda: EventTypes.get('S.END_OP')
START_ROUTE = lambda: EventTypes.get('S.START_ROUTE')
START_OP    = lambda: EventTypes.get('S.START_OP')
AUTH        = lambda: EventTypes.get('S.AUTH')
LEFT        = lambda: EventTypes.get('S.LEFT')
BROKEN      = lambda: EventTypes.get('S.BROKEN')

# Константы названий таблиц
TBL_AUTH = 'auth_sessions'
TBL_ROUTES = 'route_sessions'
TBL_OPERATIONS = 'operation_sessions'
TBL_CURRENTS = 'current_readings'