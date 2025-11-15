// WorkerStatsChart - Диаграмма анализа рабочего времени (ES5 для Appsmith)
console.log('[WorkerStatsChart] Loading');
var Chart;

function loadChartJS() {
  return new Promise(function(resolve, reject) {
    if (window.Chart) return resolve(window.Chart);
    if (document.querySelector('script[data-src*="chart.umd"]')) return resolve(true);
    var s = document.createElement('script');
    s.setAttribute('data-src', 'chart-umd');
    s.src = 'https://cdn.jsdelivr.net/npm/chart.js/dist/chart.umd.min.js';
    s.async = true;
    s.onload = function() { resolve(window.Chart); };
    s.onerror = function(e) { reject(new Error('Failed to load Chart.js')); };
    document.head.appendChild(s);
  });
}

function mountWidget() {
  console.log('[WorkerStatsChart] mountWidget called');
  var root = document.getElementById('root');
  if (!root) {
    console.error('[WorkerStatsChart] Root element not found');
    return;
  }
  root.innerHTML = '';

  var header = document.createElement('div');
  header.style.cssText = 'display:flex; align-items:center; gap:8px; margin-bottom:12px;';
  var title = document.createElement('div');
  title.style.fontWeight = '700';
  title.style.fontSize = '16px';
  title.textContent = 'Анализ рабочего времени';
  var status = document.createElement('div');
  status.style.marginLeft = '8px';
  status.style.color = 'crimson';
  status.style.fontSize = '12px';
  status.textContent = 'Инициализация...';
  header.appendChild(title);
  header.appendChild(status);

  var canvasWrap = document.createElement('div');
  canvasWrap.style.height = '350px';
  canvasWrap.style.position = 'relative';
  var canvas = document.createElement('canvas');
  canvas.style.width = '100%';
  canvas.style.height = '100%';
  canvasWrap.appendChild(canvas);

  root.appendChild(header);
  root.appendChild(canvasWrap);

  var chartInstance = null;

  function safeDestroy() {
    try {
      if (chartInstance) {
        console.log('[WorkerStatsChart] destroying chart');
        try { chartInstance.destroy(); } catch(e) {}
        chartInstance = null;
      }
    } catch (e) {}
  }

  function renderChart(data) {
    console.log('[WorkerStatsChart] renderChart called with data:', data);
    try {
      status.textContent = 'Строим диаграмму...';
      status.style.color = '#333';

      if (!data || !data.stats_hours) {
        safeDestroy();
        status.textContent = 'Нет данных';
        status.style.color = 'crimson';
        return;
      }

      var stats = data.stats_hours;
      
      // Данные для диаграммы
      var labels = ['Авторизация', 'Маршрутки', 'Операции', 'Активность тока'];
      var values = [
        stats.auth_time || 0,
        stats.routes_time || 0,
        stats.operations_time || 0,
        stats.current_activity_time || 0
      ];
      var colors = [
        'rgba(54, 162, 235, 0.8)',   // Синий - авторизация
        'rgba(255, 99, 132, 0.8)',   // Красный - маршрутки
        'rgba(75, 192, 192, 0.8)',   // Зелёный - операции
        'rgba(255, 206, 86, 0.8)'    // Жёлтый - активность тока
      ];
      var borderColors = [
        'rgba(54, 162, 235, 1)',
        'rgba(255, 99, 132, 1)',
        'rgba(75, 192, 192, 1)',
        'rgba(255, 206, 86, 1)'
      ];

      var cfg = {
        type: 'bar',
        data: {
          labels: labels,
          datasets: [{
            label: 'Время (часы)',
            data: values,
            backgroundColor: colors,
            borderColor: borderColors,
            borderWidth: 2
          }]
        },
        options: {
          responsive: true,
          maintainAspectRatio: false,
          plugins: {
            legend: {
              display: false
            },
            tooltip: {
              enabled: true,
              callbacks: {
                label: function(context) {
                  var value = context.parsed.y || 0;
                  return 'Время: ' + value.toFixed(2) + ' ч';
                }
              }
            },
            title: {
              display: true,
              text: 'Работник: ' + (data.worker_id || 'Не указан') + ' | Период: ' + (data.period || 'день'),
              font: { size: 14, weight: 'bold' }
            }
          },
          scales: {
            y: {
              beginAtZero: true,
              title: {
                display: true,
                text: 'Часы'
              },
              ticks: {
                callback: function(value) {
                  return value.toFixed(1) + ' ч';
                }
              }
            },
            x: {
              title: {
                display: false
              }
            }
          }
        }
      };

      safeDestroy();
      chartInstance = new Chart(canvas, cfg);
      
      status.textContent = 'Готово';
      status.style.color = 'green';
      
      console.log('[WorkerStatsChart] Chart created successfully');
    } catch (err) {
      console.error('[WorkerStatsChart] renderChart failed', err);
      status.textContent = 'Ошибка построения диаграммы';
      status.style.color = 'crimson';
    }
  }

  var unsub = appsmith.onModelChange(function(model) {
    try {
      renderChart(model);
    } catch(e) {
      console.error('[WorkerStatsChart] onModelChange error', e);
    }
  });

  loadChartJS().then(function(ChartJS) {
    Chart = ChartJS || window.Chart;
    console.log('[WorkerStatsChart] Chart.js loaded');
    status.textContent = 'Готов к отображению данных';
    status.style.color = '#666';
    try {
      renderChart(appsmith.model || null);
    } catch(e) {
      console.error('[WorkerStatsChart] initial render error', e);
    }
  }).catch(function(e) {
    console.error('[WorkerStatsChart] Chart.js load failed', e);
    status.textContent = 'Ошибка загрузки библиотеки';
    status.style.color = 'crimson';
  });

  return function() {
    try { unsub && unsub(); } catch(e) {}
    safeDestroy();
  };
}

appsmith.onReady(function() {
  console.log('[WorkerStatsChart] appsmith.onReady fired');
  mountWidget();
});

console.log('[WorkerStatsChart] Script loaded completely');
