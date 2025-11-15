#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
Простой тест API endpoint без requests
"""

import sys
import os
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from app.api.worker_stats import machine_chart
from flask import Flask

# Создаем тестовое Flask приложение
app = Flask(__name__)

def test_machine_chart_direct():
    """Тестируем endpoint machine_chart напрямую"""
    
    print("=== Прямое тестирование endpoint machine_chart ===\n")
    
    with app.test_request_context('/api/machine-chart'):
        try:
            response = machine_chart()
            print("✓ Endpoint выполнился успешно")
            
            if hasattr(response, 'get_json'):
                data = response.get_json()
            else:
                # Если это tuple (response, status_code)
                import json
                data = json.loads(response[0].data.decode('utf-8'))
            
            print(f"✓ Заголовок: {data.get('title')}")
            print(f"✓ X-axis: {data.get('xAxisLabel')}")
            print(f"✓ Y-axis: {data.get('yAxisLabel')}")
            print(f"✓ Количество машин: {len(data.get('chartData', []))}")
            
            print("\n--- chartData для Appsmith ---")
            chart_data = data.get('chartData', [])
            for item in chart_data:
                print(f"  {item.get('x')}: {item.get('y')} ч (цвет: {item.get('color')})")
            
            print("\n--- Пример JSON для проверки ---")
            import json
            print(json.dumps(chart_data[:2], indent=2, ensure_ascii=False))
            
        except Exception as e:
            print(f"✗ Ошибка: {e}")
            import traceback
            traceback.print_exc()

if __name__ == "__main__":
    test_machine_chart_direct()