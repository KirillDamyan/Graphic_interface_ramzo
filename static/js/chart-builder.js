// ChartBuilder – рисует ЛЮБОЙ dto из /api/chart
class ChartBuilder {
  constructor(canvasId) {
    this.canvas = document.getElementById(canvasId);
    this.chart  = null;
  }

  build(dto) {
    const cfg = this._baseConfig(dto);
    cfg.data.datasets = [];
    cfg.options.plugins.annotation.annotations = {};

    // 1. токовые отрезки
    cfg.data.datasets.push(...this._currentDataset(dto.current));

    // 2. слои → аннотации
    Object.entries(dto.layers).forEach(([type, items]) => {
      const anns = this._annotations(type, items, dto.mode);
      Object.assign(cfg.options.plugins.annotation.annotations, anns);
    });

    if (this.chart) this.chart.destroy();
    this.chart = new Chart(this.canvas, cfg);

    // стартовый масштаб Y (+30 % сверху, +10 % снизу)
    this._autoScaleY(true);
    this._bindZoomEvents();
    return this.chart;
  }

  /* ---------- зум-кнопки ---------- */
  zoomIn()  { this.chart.zoom(1.1); }
  zoomOut() { this.chart.zoom(0.9); }
  resetZoom(){ this.chart.resetZoom(); this._autoScaleY(true); }

  /* ---------- приватное ---------- */
  _baseConfig(dto) {
    return {
      type: 'line',
      data: { datasets: [] },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        interaction: { mode: 'point', intersect: false },
        scales: {
          x: {
            type: 'time',
            time: { tooltipFormat: 'HH:mm:ss dd.MM.yyyy', displayFormats: { minute: 'HH:mm', hour: 'HH:mm' } },
            title: { display: true, text: 'Время' }
          },
          y: { title: { display: true, text: 'Ток, А' } }
        },
        plugins: {
            legend: { display: false },   // ←←← отключаем общую легенду
            zoom: {
                zoom: { wheel: { enabled: true, mode: 'x' }, pinch: { enabled: true, mode: 'x' }, mode: 'x' },
                pan: { enabled: true, mode: 'x', dragModifierKey: 'shift' },
                limits: { x: { min: 'original', max: 'original' } }
            },
            tooltip: {
                mode: 'index',
                enabled: false,
                callbacks: { label: ctx => `Ток: ${ctx.parsed.y.toFixed(3)} А` } 
            },
            annotation: { 
              annotations: {},
              // ↓↓↓ отключаем модальный legend при клике
              interaction: { mode: 'none' },   // ←←← не открывать popup
              // ↓↓↓ отключаем кнопки «show/hide» аннотаций
              drawTime: 'afterDraw',           // ←←← рисуем, но не интерактив
              common: {                         // ←←← глобально
                  label: { enabled: true },
                  display: true,
                  enter: () => false,             // ←←← не реагировать на мышь
                  leave: () => false
              } 
            }
        }
      }
    };
  }

  _currentDataset(arr) {
    // горизонтальные отрезки + вертикальные линии
    const sets = [];
    arr.forEach(p => {
      sets.push({
        data: [{ x: p.tStart, y: p.value }, { x: p.tEnd, y: p.value }],
        borderColor: '#007bff', borderWidth: 3, pointRadius: 0, fill: false, showLine: true, label: '', tooltip: { enabled: true }
      });
      [p.tStart, p.tEnd].forEach(t => {
        sets.push({
          data: [{ x: t, y: 0 }, { x: t, y: p.value }],
          borderColor: '#15396a', borderWidth: 1, pointRadius: 0, fill: false, showLine: true, label: '', tooltip: { enabled: false }
        });
      });
    });
    return sets;
  }

  _annotations(type, items, mode) {
    const anns = {};
    items.forEach((it, i) => {
      const id = type + i;
      const tStart = new Date(it.tStart).getTime();
      const tEnd   = new Date(it.tEnd).getTime();
      const xMid   = (tStart + tEnd) / 2;
      const common = {
        type: 'box',
        xMin: it.tStart,
        xMax: it.tEnd,
        yMin: 0
      };

      switch (type) {
        case 'operations':{
          const yTop = () => this.chart.scales.y.max * 0.70;   // 70 %, функция!
          common.yMax = yTop;  
          common.backgroundColor = 'rgba(102, 185, 206, 0.25)'; // прозрачный голубой
          anns[id] = common;                                   // просто дополняем
          anns[id + '_lbl'] = {
            type: 'label',
            xValue: xMid,
            yValue: () => yTop() * 0.95,
            content: it.label,
            color: '#0b3d6f',
            font: { size: 14, weight: 'bold' },
            backgroundColor: 'rgba(255,255,255,0.7)',
            borderRadius: 4,
            padding: 4
          };
          break;
        }
        case 'routes': {
          const yTop = () => this.chart.scales.y.max * 0.80;
          common.yMax = yTop;
          common.backgroundColor = 'rgba(255, 182, 193, 0.35)';
          anns[id] = common;
          anns[id + '_lbl'] = {
            type: 'label',
            xValue: xMid,
            yValue: () => yTop() * 0.95,
            content: it.label,
            color: '#6b0f1a',
            font: { size: 14, weight: 'bold' },
            backgroundColor: 'rgba(255,255,255,0.7)',
            borderRadius: 4,
            padding: 4
          };
          break;
        }
        case 'break': {
          const yTop = () => this.chart.scales.y.max * 0.75;
          common.yMax = yTop;
          common.backgroundColor = 'rgba(255, 105, 180, 0.15)';
          common.borderDash = [6, 6];
          anns[id] = common;
          anns[id + '_lbl'] = {
            type: 'label',
            xValue: xMid,
            yValue: () => yTop() * 0.95,
            content: it.label,
            color: '#ff69b4',
            font: { size: 14, weight: 'bold' },
            backgroundColor: 'rgba(255,255,255,0.7)',
            borderRadius: 4,
            padding: 4
          };
          break;
        }
        case 'auth': {
          const yLine = () => this.chart.scales.y.max * 0.85;
          // const yAbove = yLine() * 1.02;   // на 2 % выше линии
          common.type = 'line';
          common.yMin = yLine;
          common.yMax = yLine;
          common.borderColor = '#666';
          common.borderWidth = 2;
          common.borderDash = [6, 6];
          anns[id] = common;
          anns[id + '_lbl'] = {
            type: 'label',
            xValue: xMid,
            yValue: () => yLine() * 1,
            content: it.label,
            color: '#333',
            font: { size: 14, weight: 'bold' },
            backgroundColor: 'rgba(255,255,255,0.7)',
            borderRadius: 4,
            padding: 4
          };
          break;
        }
        case 'failures': {
          const yTop = () => this.chart.scales.y.max * 0.95;   // выше всех (95 %)
          const machineInfo = it.label || 'Неисправность';     // "MCH-001 (Panasonic)"

          anns[id] = {
            type: 'box',
            xMin: tStart,        // ← число (ms)
            xMax: tEnd,          // ← число (ms)
            yMin: 0,
            yMax: yTop,
            backgroundColor: 'rgba(255, 221, 0, 0.85)'
          };

          /* 2. подпись */
          anns[id + '_lbl'] = {
            type: 'label',
            xValue: xMid,        // ← число (ms)
            yValue: () => yTop() * 0.97,
            content: '⚠ ' + machineInfo,
            color: '#6b4f00',
            font: { size: 14, weight: 'bold' },
            backgroundColor: 'rgba(255,255,255,0.9)',
            borderRadius: 4,
            padding: 4
          };
          break;
        }
      }
      anns[id] = common;
    });
    return anns;
  }

  _autoScaleY(isInitial = false) {
    const chart = this.chart;
    const { min: xMin, max: xMax } = chart.scales.x;
    let yMin = Infinity, yMax = -Infinity;

    // считаем только горизонтальные отрезки
    chart.data.datasets.forEach(ds => {
      const isVert = ds.data.length === 2 && ds.data[0].y === 0;
      if (isVert) return;
      ds.data.forEach(p => {
        if (p.x >= xMin && p.x <= xMax) {
          yMin = Math.min(yMin, p.y);
          yMax = Math.max(yMax, p.y);
        }
      });
    });
    if (!isFinite(yMin)) return;

    const range = yMax - yMin;
    const pad = range * 0.05 || 1;
    const newMin = Math.max(0, yMin - (isInitial ? range * 0.10 : pad));
    const newMax = yMax + (isInitial ? range * 0.30 : pad);

    chart.scales.y.options.min = newMin;
    chart.scales.y.options.max = newMax;

    // подгоняем высоты слоёв
    Object.values(chart.options.plugins.annotation.annotations).forEach(a => {
      if (a.id.startsWith('operations') || a.id.startsWith('break')) a.yMax = newMax * 0.70;
      if (a.id.startsWith('routes'))     a.yMax = newMax * 0.80;
      if (a.id.startsWith('auth'))      { a.yMin = newMax * 0.85; a.yMax = newMax * 0.85; }
    });

    chart.update('none');
  }

  _bindZoomEvents() {
    this.chart.options.plugins.zoom.zoom.onZoom   = () => this._autoScaleY();
    this.chart.options.plugins.zoom.pan.onPan     = () => this._autoScaleY();
  }
}