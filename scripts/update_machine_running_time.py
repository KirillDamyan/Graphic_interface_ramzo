#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
АВТОМАТИЗАЦИЯ ОБНОВЛЕНИЯ НАРАБОТКИ ШВЕЙНЫХ МАШИН
===============================================
Альтернативный способ через Python + Task Scheduler (Windows)

Использование:
1. Настройте параметры подключения к БД в db_constants.py
2. Запустите скрипт: python update_machine_running_time.py
3. Настройте Task Scheduler для ежедневного запуска в 21:00

Автор: AI Assistant
Дата: 2025-01-XX
"""

import sys
import os
from datetime import datetime, timedelta
import logging

# Добавляем текущую папку в путь для импорта модулей
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

try:
    from db_constants import *
    from db import get_connection
except ImportError as e:
    print(f"Ошибка импорта: {e}")
    print("Убедитесь, что файлы db_constants.py и db.py находятся в той же папке")
    sys.exit(1)

# Настройка логирования
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s',
    handlers=[
        logging.FileHandler('machine_running_time.log', encoding='utf-8'),
        logging.StreamHandler()
    ]
)

logger = logging.getLogger(__name__)

def update_machine_running_time():
    """
    Обновляет наработку всех швейных машин с последнего техобслуживания
    """
    connection = None
    try:
        # Подключение к БД
        connection = get_connection()
        cursor = connection.cursor()
        
        logger.info("Начинаем обновление наработки швейных машин...")
        
        # Определяем название таблицы машин (проверяем обе возможные)
        cursor.execute("SHOW TABLES LIKE 'sewing_machines'")
        machines_table = 'sewing_machines' if cursor.fetchone() else 'machines'
        
        logger.info(f"Используем таблицу: {machines_table}")
        
        # Получаем список всех машин
        cursor.execute(f"""
            SELECT machine_id, 
                   COALESCE(last_tech_service, '1970-01-01 00:00:00') as last_service
            FROM {machines_table}
        """)
        
        machines = cursor.fetchall()
        logger.info(f"Найдено машин для обновления: {len(machines)}")
        
        total_updated = 0
        
        for machine_id, last_service in machines:
            try:
                # Вычисляем общее время работы машины с последнего ТО
                cursor.execute("""
                    SELECT 
                        COALESCE(SUM(
                            TIMESTAMPDIFF(MICROSECOND, psd.measure_time_start, psd.measure_time_stop) / 1000000.0
                        ), 0) as total_seconds
                    FROM power_sensor_data psd
                    JOIN worker_events we ON psd.event_id = we.event_id
                    WHERE we.machine_id = %s
                      AND psd.measure_time_start >= %s
                      AND psd.no_operation = 0
                """, (machine_id, last_service))
                
                result = cursor.fetchone()
                total_seconds = result[0] if result else 0
                
                # Конвертируем секунды в часы
                total_hours = round(total_seconds / 3600.0, 2)
                
                # Обновляем наработку машины
                cursor.execute(f"""
                    UPDATE {machines_table}
                    SET running_time = %s,
                        last_running_update = NOW()
                    WHERE machine_id = %s
                """, (total_hours, machine_id))
                
                logger.info(f"Машина ID:{machine_id} - Наработка: {total_hours} часов")
                total_updated += 1
                
            except Exception as e:
                logger.error(f"Ошибка при обновлении машины ID:{machine_id}: {e}")
                continue
        
        # Подтверждаем изменения
        connection.commit()
        logger.info(f"Обновление завершено! Обновлено машин: {total_updated}")
        
        # Добавляем запись в лог автоматизации
        try:
            cursor.execute("""
                INSERT INTO automation_log (log_time, procedure_name, message) 
                VALUES (NOW(), 'Python_UpdateMachineRunningTime', %s)
            """, (f"Обновлено машин: {total_updated}",))
            connection.commit()
        except Exception as e:
            logger.warning(f"Не удалось записать в automation_log: {e}")
        
        return True
        
    except Exception as e:
        logger.error(f"Критическая ошибка: {e}")
        if connection:
            connection.rollback()
        return False
        
    finally:
        if connection:
            connection.close()

def create_automation_log_table():
    """
    Создаёт таблицу логов автоматизации если её нет
    """
    connection = None
    try:
        connection = get_connection()
        cursor = connection.cursor()
        
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS automation_log (
                log_id INT AUTO_INCREMENT PRIMARY KEY,
                log_time DATETIME NOT NULL,
                procedure_name VARCHAR(100) NOT NULL,
                message TEXT,
                INDEX idx_log_time (log_time),
                INDEX idx_procedure (procedure_name)
            ) COMMENT='Логи автоматических процедур'
        """)
        
        connection.commit()
        logger.info("Таблица automation_log проверена/создана")
        
    except Exception as e:
        logger.error(f"Ошибка создания таблицы automation_log: {e}")
    finally:
        if connection:
            connection.close()

def check_database_structure():
    """
    Проверяет структуру БД и выводит информацию
    """
    connection = None
    try:
        connection = get_connection()
        cursor = connection.cursor()
        
        # Проверяем какие таблицы машин есть
        cursor.execute("SHOW TABLES LIKE '%machine%'")
        machine_tables = [row[0] for row in cursor.fetchall()]
        logger.info(f"Найдены таблицы машин: {machine_tables}")
        
        # Проверяем колонки в основной таблице машин
        table_name = 'sewing_machines' if 'sewing_machines' in machine_tables else 'machines'
        cursor.execute(f"DESCRIBE {table_name}")
        columns = [row[0] for row in cursor.fetchall()]
        logger.info(f"Колонки в {table_name}: {columns}")
        
        # Проверяем есть ли running_time
        if 'running_time' not in columns:
            logger.warning(f"ВНИМАНИЕ: Колонка 'running_time' не найдена в таблице {table_name}")
            logger.info("Необходимо добавить колонку: ALTER TABLE {table_name} ADD COLUMN running_time DECIMAL(10,2)")
        
        return True
        
    except Exception as e:
        logger.error(f"Ошибка проверки структуры БД: {e}")
        return False
    finally:
        if connection:
            connection.close()

def main():
    """
    Главная функция
    """
    print("=" * 60)
    print("ОБНОВЛЕНИЕ НАРАБОТКИ ШВЕЙНЫХ МАШИН")
    print("=" * 60)
    
    # Проверяем структуру БД
    if not check_database_structure():
        print("Ошибка при проверке структуры БД")
        return False
    
    # Создаём таблицу логов если нужно
    create_automation_log_table()
    
    # Выполняем обновление
    success = update_machine_running_time()
    
    if success:
        print("✅ Обновление наработки машин выполнено успешно!")
        print("📋 Проверьте логи в файле machine_running_time.log")
        return True
    else:
        print("❌ Ошибка при обновлении наработки машин!")
        print("📋 Проверьте логи для получения подробностей")
        return False

if __name__ == "__main__":
    try:
        success = main()
        sys.exit(0 if success else 1)
    except KeyboardInterrupt:
        print("\n⏹️  Операция прервана пользователем")
        sys.exit(1)
    except Exception as e:
        logger.error(f"Неожиданная ошибка: {e}")
        print(f"❌ Критическая ошибка: {e}")
        sys.exit(1)