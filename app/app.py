# app.py
from flask import Flask, render_template, jsonify, request
import sys
import os
sys.path.append(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from providers.worker import WorkerProvider
from providers.route  import RouteProvider
from providers.machine import MachineProvider
from .api.worker_stats import worker_stats_bp
import json

# Указываем правильные пути к templates и static папкам
template_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'templates')
static_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'static')

app = Flask(__name__, template_folder=template_dir, static_folder=static_dir)

# Регистрируем blueprint для статистики работников
app.register_blueprint(worker_stats_bp)

# ---------- единый провайдер-роутер ----------
PROVIDERS = {
    'worker':  WorkerProvider(),
    'route':   RouteProvider(),
    'machine': MachineProvider()
}

# ---------- главная страница ----------
@app.route('/')
def index():
    from .db import get_db_connection
    conn = get_db_connection()
    cur  = conn.cursor()

    # списки для автокомплита
    cur.execute("SELECT worker_name FROM workers ORDER BY worker_name")
    workers = [r[0] for r in cur.fetchall()]

    cur.execute("SELECT route_name FROM route_sheets ORDER BY route_name")
    routes = [r[0] for r in cur.fetchall()]

    cur.execute("SELECT machine_id, machine_number, machine_name FROM sewing_machines ORDER BY machine_number")
    machines = [{"id": i, "number": n, "name": m, "displayName": f"{n} ({m})"} 
                for i, n, m in cur.fetchall()]

    conn.close()
    return render_template('index.html',
                           workers=workers,
                           routes=routes,
                           machines=json.dumps(machines, ensure_ascii=False))

# ---------- единый API для любого режима ----------
@app.route('/api/chart')
def api_chart():
    mode   = request.args.get('mode')          # worker | route | machine
    id_    = request.args.get('id')            # имя / код / номер
    period = request.args.get('period', 'day')

    if mode not in PROVIDERS:
        return jsonify({"error": "Unknown mode"}), 400
    if not id_:
        return jsonify({"error": "ID required"}), 400

    dto = PROVIDERS[mode].get_dto(id_, period)
    return jsonify(dto)

# ---------- вспомогательные API для автокомплита ----------
@app.route('/api/workers')
def api_workers():
    from .db import get_db_connection
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("SELECT worker_name FROM workers ORDER BY worker_name")
    lst = [r[0] for r in cur.fetchall()]
    conn.close()
    search = request.args.get('q', '').lower()
    if search:
        lst = [w for w in lst if search in w.lower()]
    return jsonify(lst)

@app.route('/api/routes')
def api_routes():
    from .db import get_db_connection
    conn = get_db_connection()
    cur = conn.cursor()
    cur.execute("SELECT route_name FROM route_sheets ORDER BY route_name")
    lst = [r[0] for r in cur.fetchall()]
    conn.close()
    search = request.args.get('q', '').lower()
    if search:
        lst = [r for r in lst if search in r.lower()]
    return jsonify(lst)
# @app.route('/api/machines')
# def api_machines():
#     from db import get_db_connection
#     conn = get_db_connection()
#     cur = conn.cursor()
#     cur.execute("SELECT machine_number, machine_name FROM sewing_machines ORDER BY machine_number")
#     lst = [{"number": n, "name": m, "displayName": f"{n} ({m})"} for n, m in cur.fetchall()]
#     conn.close()

#     search = request.args.get('q', '').lower()
#     if search:
#         lst = [it for it in lst if search in it['displayName'].lower()]
#     return jsonify(lst)
@app.route('/api/machines')
def api_machines():
    from .db import get_db_connection
    # from flask import request, jsonify

    conn = get_db_connection()
    if not conn:
        return jsonify([]), 500
    cur = conn.cursor()
    cur.execute("SELECT machine_number, machine_name FROM sewing_machines ORDER BY machine_number")
    lst = [f"{n} ({m})" for n, m in cur.fetchall()]
    conn.close()

    search = request.args.get('q', '').lower()
    if search:
        lst = [it for it in lst if search in it.lower()]
    return jsonify(lst)
if __name__ == '__main__':
    app.run(debug=True, host='0.0.0.0', port=5000)