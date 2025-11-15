#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Тестовый скрипт для проверки endpoint /api/machine-chart
"""

import requests
import json

def test_machine_chart():
    """Тестируем endpoint для диаграммы машин"""
    base_url = "http://localhost:5000"
    
    # Тест 1: Получить все машины без выбранной
    print("=== Тест 1: Все машины ===")
    try:
        response = requests.get(f"{base_url}/api/machine-chart")
        if response.status_code == 200:
            data = response.json()
            print(f"Получено {len(data['machines'])} машин:")
            for machine in data['machines']:
                print(f"  {machine['machine_number']}: {machine['running_time']} ч (выбрана: {machine['is_selected']})")
        else:
            print(f"Ошибка: {response.status_code} - {response.text}")
    except Exception as e:
        print(f"Ошибка подключения: {e}")
    
    print()
    
    # Тест 2: Выбрать конкретную машину  
    print("=== Тест 2: Выбранная машина (ID=2) ===")
    try:
        response = requests.get(f"{base_url}/api/machine-chart?selected_machine_id=2")
        if response.status_code == 200:
            data = response.json()
            print(f"Выбрана машина ID: {data['selected_machine_id']}")
            for machine in data['machines']:
                selected_mark = " ← ВЫБРАНА" if machine['is_selected'] else ""
                print(f"  {machine['machine_number']}: {machine['running_time']} ч{selected_mark}")
        else:
            print(f"Ошибка: {response.status_code} - {response.text}")
    except Exception as e:
        print(f"Ошибка подключения: {e}")

if __name__ == "__main__":
    test_machine_chart()