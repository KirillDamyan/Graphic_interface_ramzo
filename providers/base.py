# providers/base.py
from abc import ABC, abstractmethod
from datetime import datetime, timedelta
from db import get_db_connection

class DataProvider(ABC):
    @abstractmethod
    def get_dto(self, id_: str, period: str) -> dict:
        """
        Должен вернуть единый DTO:
        {
          "mode": "worker"|"route"|"machine",
          "period": "day"|"week"|"month",
          "timeStart": "2025-09-22T07:00:00",
          "timeEnd": "...",
          "current": [...],
          "layers": {
            "operations": [...],
            "routes": [...],
            "auth": [...],
            "break": [...],
            "failures": [...]
          }
        }
        """
        raise NotImplementedError

    # ---------- универсальный расчёт временного окна ----------
    def _time_window(self, period: str, last_date: datetime):
        if period == 'day':
            start = last_date.replace(hour=0, minute=0, second=0, microsecond=0)
            end   = start + timedelta(days=1)
        elif period == 'week':
            end   = datetime.now().replace(hour=23, minute=59, second=59, microsecond=999999)
            start = end - timedelta(days=7)
        elif period == 'month':
            end   = datetime.now().replace(hour=23, minute=59, second=59, microsecond=999999)
            start = end - timedelta(days=30)
        else:
            start = datetime.now().replace(hour=0, minute=0, second=0, microsecond=0)
            end   = start + timedelta(days=1)
        return start, end
    
    def _last_active_day(self, sql: str, params: tuple) -> datetime:
        """
        Выполняет переданный SQL (должен возвращать 1 столбец datetime),
        возвращает последний активный день (секунды обнуляет) либо today.
        """
        conn = get_db_connection()
        cur = conn.cursor()
        cur.execute(sql, params)
        row = cur.fetchone()
        conn.close()
        last = row[0] if row and row[0] else datetime.now()
        return last.replace(hour=0, minute=0, second=0, microsecond=0)

    # ---------- универсальное время ----------
    def _active_time_window(self, period: str, last_day: datetime) -> tuple[datetime, datetime]:
        if period == 'day':
            start = last_day
            end   = start + timedelta(days=1)
        elif period == 'week':
            end   = last_day + timedelta(days=1)   # до 00:00 следующего дня
            start = end - timedelta(days=7)
        elif period == 'month':
            end   = last_day + timedelta(days=1)
            start = end - timedelta(days=30)
        else:   # fallback
            start = last_day
            end   = start + timedelta(days=1)
        return start, end