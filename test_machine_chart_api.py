#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Тестирование API endpoint для диаграммы машин в формате Appsmith
"""

import requests
import json

def test_machine_chart_api():
    """Тестирует API endpoint /api/machine-chart для Appsmith Chart widget"""
    
    base_url = "http://localhost:5000"
    
    print("=== Тестирование API endpoint /api/machine-chart для Appsmith ===\n")
    
    # Тест 1: Получение данных для Chart widget без выбранной машины
    print("1. Тест: Данные для Chart widget (без выбранной машины)")
    try:
        response = requests.get(f"{base_url}/api/machine-chart")
        if response.status_code == 200:
            data = response.json()
            print(f"✓ Статус: {response.status_code}")
            print(f"✓ Заголовок: {data['title']}")
            print(f"✓ Подпись X: {data['xAxisLabel']}")
            print(f"✓ Подпись Y: {data['yAxisLabel']}")
            print(f"✓ Всего машин: {data['totalMachines']}")
            print("✓ Данные для Chart widget:")
            for item in data['chartData']:
                print(f"  {item['x']}: {item['y']} ч (цвет: {item['color']})")
            print()
        else:
            print(f"✗ Ошибка: {response.status_code}")
            print(f"✗ Ответ: {response.text}")
    except requests.exceptions.ConnectionError:
        print("✗ Ошибка: Не удается подключиться к серверу. Убедитесь, что Flask приложение запущено.")
        print("   Запустите: python run.py")
        return
    except Exception as e:
        print(f"✗ Ошибка: {e}")
        return
    
    # Тест 2: Получение данных с выбранной машиной (ID=2)
    print("2. Тест: Данные с выбранной машиной (ID=2)")
    try:
        response = requests.get(f"{base_url}/api/machine-chart?selected_machine_id=2")
        if response.status_code == 200:
            data = response.json()
            print(f"✓ Статус: {response.status_code}")
            print(f"✓ Выбранная машина ID: {data['selectedMachineId']}")
            print("✓ Данные для Chart widget с выделением:")
            for item in data['chartData']:
                status = " ← ВЫБРАНА" if item['color'] == "#ff6b6b" else ""
                print(f"  {item['x']}: {item['y']} ч (цвет: {item['color']}){status}")
            print()
        else:
            print(f"✗ Ошибка: {response.status_code}")
            print(f"✗ Ответ: {response.text}")
    except Exception as e:
        print(f"✗ Ошибка: {e}")
    
    # Тест 3: Формат для Appsmith Chart widget
    print("3. Тест: Готовый код для Appsmith Chart widget")
    try:
        response = requests.get(f"{base_url}/api/machine-chart?selected_machine_id=3")
        if response.status_code == 200:
            data = response.json()
            print("✓ Код для настройки Chart widget в Appsmith:")
            print("\n--- Chart series (Series data) ---")
            print("{{MachineChartAPI.data.chartData}}")
            
            print("\n--- Title ---")
            print("{{MachineChartAPI.data.title}}")
            
            print("\n--- X-axis label ---") 
            print("{{MachineChartAPI.data.xAxisLabel}}")
            
            print("\n--- Y-axis label ---")
            print("{{MachineChartAPI.data.yAxisLabel}}")
            
            print("\n--- Пример данных chartData ---")
            print(json.dumps(data['chartData'], indent=2, ensure_ascii=False))
            
            print("\n--- Детальная информация о машинах ---")
            for machine in data['machines']:
                status = " (ВЫБРАНА)" if machine['is_selected'] else ""
                print(f"  {machine['machine_number']}: {machine['machine_name']} - {machine['running_time']} ч{status}")
            
        else:
            print(f"✗ Ошибка: {response.status_code}")
    except Exception as e:
        print(f"✗ Ошибка: {e}")

if __name__ == "__main__":
    test_machine_chart_api()