// ViewController – следит за полями, ходит в /api/chart, перестраивает график
class ViewController {
  constructor() {
    this.builder = new ChartBuilder('powerChart');
    this.statsPanel = new StatsPanel('statsPanel');
    this.urlWorkers = '/api/workers';
    this.urlRoutes  = '/api/routes';
    this.urlChart   = '/api/chart';
    this.urlMachines = '/api/machines';

    this._initAutocomplete();
    this._bindEvents();
    this._preloadLists();
  }

  /* ---------- автокомплит ---------- */
  _initAutocomplete() {
    this._ac('#workerInput', this.urlWorkers);
    this._ac('#routeInput',  this.urlRoutes);
    this._ac('#machineInput',this.urlMachines); // машинки приехали в HTML
  }
  _ac(selector, endpoint) {
    const inp = document.querySelector(selector);
    let arr = [];
    fetch(endpoint)
      .then(r => r.json())
      .then(list => { arr = list; });
    // простейший фильтр-автокомплит (можно заменить на нормальный)
    inp.addEventListener('input', () => {
      const val = inp.value.toLowerCase();
      const box = inp.parentElement.querySelector('.autocomplete-items') || document.createElement('div');
      box.className = 'autocomplete-items';
      inp.parentElement.appendChild(box);
      box.innerHTML = '';

      if (!arr || !arr.length) return;

      arr.filter(it => it.toLowerCase().includes(val))
        .slice(0,5)
        .forEach(it => {
          const div = document.createElement('div');
          div.textContent = it;
          div.onclick = () => { inp.value = it; box.innerHTML = ''; this._rebuild(); };
          box.appendChild(div);
        });
    });
  }

  /* ---------- события ---------- */
  _bindEvents() {
    ['workerInput','routeInput','machineInput','periodSelect'].forEach(id =>
      document.getElementById(id).addEventListener('change', () => this._rebuild())
    );
  }

  _rebuild() {
    const mode = this._detectMode();
    const id   = this._detectId(mode);
    if (!id) { this.builder.chart?.destroy(); document.getElementById('chartStatus').textContent = 'Выберите объект'; return; }

    document.getElementById('chartStatus').textContent = 'Загрузка...';
    fetch(`${this.urlChart}?mode=${mode}&id=${encodeURIComponent(id)}&period=${document.getElementById('periodSelect').value}`)
      .then(r => r.json())
      .then(dto => {
        this.builder.build(dto);
        statsPanel.render(dto.stats);
        /* заставляем flex пересчитать высоту */
        window.dispatchEvent(new Event('resize'));
        document.getElementById('chartStatus').textContent = `Готово (${dto.current.length} отрезков)`;
      })
      .catch(err => { console.error(err); document.getElementById('chartStatus').textContent = 'Ошибка загрузки'; });
  }

  _detectMode() {
    if (document.getElementById('workerInput').value)  return 'worker';
    if (document.getElementById('routeInput').value)   return 'route';
    if (document.getElementById('machineInput').value) return 'machine';
    return null;
  }
  _detectId(mode) {
    if (!mode) return null;
    const val = document.getElementById(mode+'Input').value;
    if (!val) return null;
    // для машинки выделяем инв.номер
    return mode === 'machine' ? val.split(' ')[0] : val;
  }

  /* ---------- предзагрузка списков ---------- */
  _preloadLists() {
    fetch(this.urlWorkers).then(r => r.json()).then(list => { this._workers = list; });
    fetch(this.urlRoutes).then(r => r.json()).then(list => { this._routes  = list; });
  }
}