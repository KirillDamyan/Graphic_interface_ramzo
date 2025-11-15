#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Прямое тестирование данных из таблицы sewing_machines
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from app.db import get_db_connection

def test_sewing_machines_data():
    """Проверяем данные в таблице sewing_machines"""
    try:
        conn = get_db_connection()
        cur = conn.cursor()
        
        # Проверяем структуру таблицы
        print("=== Структура таблицы sewing_machines ===")
        cur.execute("DESCRIBE sewing_machines")
        columns = cur.fetchall()
        for col in columns:
            print(f"  {col[0]}: {col[1]} ({col[2]})")
        
        print("\n=== Данные в таблице (отсортированы по running_time DESC) ===")
        cur.execute("""
            SELECT 
                machine_id,
                machine_name,
                machine_number,
                running_time,
                last_tech_service
            FROM sewing_machines 
            ORDER BY running_time DESC
        """)
        
        machines = cur.fetchall()
        print(f"Найдено {len(machines)} машин:")
        
        for machine in machines:
            machine_id, machine_name, machine_number, running_time, last_tech_service = machine
            # Генерируем номер машины если его нет
            display_number = machine_number or f"MCH-{machine_id:03d}"
            display_name = machine_name or "Unknown"
            running_hours = float(running_time or 0)
            
            print(f"  ID: {machine_id}")
            print(f"    Номер: {display_number}")  
            print(f"    Модель: {display_name}")
            print(f"    Наработка: {running_hours} ч")
            print(f"    Последнее ТО: {last_tech_service}")
            print()
        
        conn.close()
        
    except Exception as e:
        print(f"Ошибка: {e}")

if __name__ == "__main__":
    test_sewing_machines_data()