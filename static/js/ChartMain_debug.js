// ChartMain_debug - ES5 compatible version for Appsmith Acorn parser
console.log('[ChartMain_debug] Loading, version: 2025-10-17-ES5');
var Chart, annotationPlugin, zoomPlugin;

function loadScript(url, globalName) {
  return new Promise(function(resolve, reject) {
	if (globalName && window[globalName]) return resolve(window[globalName]);
	var selector = 'script[data-src="' + url + '"]';
	if (document.querySelector(selector)) return resolve(true);
	var s = document.createElement('script');
	s.setAttribute('data-src', url);
	s.src = url;
	s.async = true;
	s.onload = function() { resolve(globalName ? window[globalName] : true); };
	s.onerror = function(e) { reject(new Error('Failed to load ' + url)); };
	document.head.appendChild(s);
  });
}

function ensureChartLoaded(diagnostics) {
  return new Promise(function(resolve, reject) {
	diagnostics && diagnostics.push('loading chart.umd');
	loadScript('https://cdn.jsdelivr.net/npm/chart.js/dist/chart.umd.min.js', 'Chart')
	  .then(function() {
		diagnostics && diagnostics.push('loading date-adapter');
		return loadScript('https://cdn.jsdelivr.net/npm/chartjs-adapter-date-fns/dist/chartjs-adapter-date-fns.bundle.min.js');
	  })
	  .then(function() {
		diagnostics && diagnostics.push('loading annotation');
		return loadScript('https://cdn.jsdelivr.net/npm/chartjs-plugin-annotation@2.1.1/dist/chartjs-plugin-annotation.min.js', 'ChartAnnotation');
	  })
	  .then(function() {
		diagnostics && diagnostics.push('loading zoom');
		return loadScript('https://cdn.jsdelivr.net/npm/chartjs-plugin-zoom@2.0.1/dist/chartjs-plugin-zoom.min.js', 'ChartZoom');
	  })
	  .then(function() {
		Chart = window.Chart || (window.chartjs && window.chartjs.Chart);
		annotationPlugin = window.ChartAnnotation || (window.Chart && window.Chart.annotation) || window.Annotation;
		zoomPlugin = window.ChartZoom || (window.Chart && window.Chart.zoom);
		if (!Chart) throw new Error('Chart not found after UMD load');
		try { Chart.register(annotationPlugin, zoomPlugin); } catch (e) {}
		resolve(true);
	  })
	  .catch(function(e) {
		console.error('[ChartMain_debug] ensureChartLoaded failed', e);
		reject(e);
	  });
  });
}

function buildDatasets(currentArr) {
	var sets = [];
	if (!Array.isArray(currentArr)) return sets;
	var toISO = function(t) {
	  if (t === null || t === undefined) return t;
	  if (typeof t === 'string') return t;
	  if (typeof t === 'number') return new Date(t).toISOString();
	  if (t instanceof Date) return t.toISOString();
	  try { return new Date(t).toISOString(); } catch (e) { return t; }
	};
	currentArr.forEach(function(p) {
		try {
			sets.push({
				data: [{ x: toISO(p.tStart), y: p.value }, { x: toISO(p.tEnd), y: p.value }],
				borderColor: '#007bff', borderWidth: 3, pointRadius: 0, fill: false, showLine: true
			});
			[p.tStart, p.tEnd].forEach(function(t) {
				var tx = toISO(t);
				sets.push({
					data: [{ x: tx, y: 0 }, { x: tx, y: p.value }],
					borderColor: '#15396a', borderWidth: 1, pointRadius: 0, fill: false, showLine: true
				});
			});
		} catch (e) {
			console.warn('[ChartMain_debug] bad current element', p, e);
		}
	});
	return sets;
}

function buildAnnotations(layers, chartRef) {
	var anns = {};
	if (!layers) return anns;
	var toISO = function(t) {
	  if (t === null || t === undefined) return t;
	  if (typeof t === 'string') return t;
	  if (typeof t === 'number') return new Date(t).toISOString();
	  if (t instanceof Date) return t.toISOString();
	  try { return new Date(t).toISOString(); } catch (e) { return t; }
	};
	Object.keys(layers).forEach(function(type) {
		var items = layers[type];
		if (!Array.isArray(items)) return;
		items.forEach(function(it, i) {
			var id = type + '_' + i;
			var xMid = (function() {
				try {
					var s = new Date(it.tStart).getTime();
					var e = new Date(it.tEnd).getTime();
					return new Date((s + e) / 2).toISOString();
				} catch (e) { return toISO(it.tStart); }
			})();
			var getY = function(factor) {
				return function() {
					var ch = chartRef.current;
					if (!ch) return 1;
					var ymax = (ch.scales && ch.scales.y && ch.scales.y.max != null) ? ch.scales.y.max : 1;
					return ymax * factor;
				};
			};
			if (type === 'operations') {
				anns[id] = { type: 'box', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: 0, yMax: getY(0.7), backgroundColor: 'rgba(102,185,206,0.25)' };
				anns[id + '_lbl'] = { type: 'label', xValue: xMid, yValue: function() { return getY(0.7)() * 0.95; }, content: (it.label != null ? String(it.label) : 'op'), backgroundColor: 'rgba(255,255,255,0.7)' };
			} else if (type === 'routes') {
				anns[id] = { type: 'box', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: 0, yMax: getY(0.8), backgroundColor: 'rgba(255,182,193,0.35)' };
				anns[id + '_lbl'] = { type: 'label', xValue: xMid, yValue: function() { return getY(0.8)() * 0.95; }, content: (it.label != null ? String(it.label) : 'route'), backgroundColor: 'rgba(255,255,255,0.7)' };
			} else if (type === 'break') {
				anns[id] = { type: 'box', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: 0, yMax: getY(0.75), backgroundColor: 'rgba(255,105,180,0.15)', borderDash: [6,6] };
				anns[id + '_lbl'] = { type: 'label', xValue: xMid, yValue: function() { return getY(0.75)() * 0.95; }, content: (it.label != null ? String(it.label) : 'break'), backgroundColor: 'rgba(255,255,255,0.7)' };
			} else if (type === 'auth') {
				anns[id] = { type: 'line', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: getY(0.85), yMax: getY(0.85), borderColor: '#666', borderDash: [6,6] };
				anns[id + '_lbl'] = { type: 'label', xValue: xMid, yValue: getY(0.85), content: (it.label != null ? String(it.label) : 'auth'), backgroundColor: 'rgba(255,255,255,0.7)' };
			} else if (type === 'failures') {
				anns[id] = { type: 'box', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: 0, yMax: getY(0.95), backgroundColor: 'rgba(255,221,0,0.85)' };
				anns[id + '_lbl'] = { type: 'label', xValue: xMid, yValue: function() { return getY(0.95)() * 0.97; }, content: (it.label != null ? String(it.label) : 'failure'), backgroundColor: 'rgba(255,255,255,0.9)' };
			} else {
				anns[id] = { type: 'box', xMin: toISO(it.tStart), xMax: toISO(it.tEnd), yMin: 0, yMax: getY(0.6), backgroundColor: 'rgba(200,200,200,0.2)' };
			}
		});
	});
	return anns;
}

function autoScaleY(chart) {
	if (!chart) return;
	var xScale = chart.scales && chart.scales.x;
	if (!xScale) return;
	var xMin = xScale.min, xMax = xScale.max;
	var yMin = Infinity, yMax = -Infinity;
	chart.data.datasets.forEach(function(ds) {
		var isVert = Array.isArray(ds.data) && ds.data.length === 2 && ds.data[0].y === 0;
		if (isVert) return;
		ds.data.forEach(function(p) {
			try {
				var px = new Date(p.x).getTime();
				if ((xMin === undefined || px >= new Date(xMin).getTime()) && (xMax === undefined || px <= new Date(xMax).getTime())) {
					yMin = Math.min(yMin, p.y);
					yMax = Math.max(yMax, p.y);
				}
			} catch (e) {}
		});
	});
	if (!isFinite(yMin)) return;
	var range = yMax - yMin;
	var newMin = Math.max(0, yMin - range*0.10);
	var newMax = yMax + range*0.30;
	chart.options.scales = chart.options.scales || {};
	chart.options.scales.y = chart.options.scales.y || {};
	chart.options.scales.y.min = newMin;
	chart.options.scales.y.max = newMax;
	var anns = chart.options && chart.options.plugins && chart.options.plugins.annotation && chart.options.plugins.annotation.annotations;
	if (anns) {
		Object.keys(anns).forEach(function(k) {
			var kStr = String(k);
			if (kStr.indexOf('operations') === 0 || kStr.indexOf('break') === 0) anns[k].yMax = newMax * 0.7;
			if (kStr.indexOf('routes') === 0) anns[k].yMax = newMax * 0.8;
			if (kStr.indexOf('auth') === 0) { anns[k].yMin = newMax * 0.85; anns[k].yMax = newMax * 0.85; }
		});
	}
	chart.update('none');
}

function mountWidget() {
	console.log('[ChartMain_debug] mountWidget called');
	var root = document.getElementById('root');
	if (!root) { console.error('[ChartMain_debug] Root element not found'); return; }
	root.innerHTML = '';

	var header = document.createElement('div');
	header.style.display = 'flex';
	header.style.alignItems = 'center';
	header.style.gap = '8px';
	var title = document.createElement('div');
	title.style.fontWeight = '700';
	title.textContent = 'График тока';
	var status = document.createElement('div');
	status.style.marginLeft = '8px';
	status.style.color = 'crimson';
	status.textContent = 'Инициализация...';
	header.appendChild(title);
	header.appendChild(status);

	var canvasWrap = document.createElement('div');
	canvasWrap.style.height = '300px';
	canvasWrap.style.marginTop = '8px';
	var canvas = document.createElement('canvas');
	canvas.style.width = '100%';
	canvas.style.height = '100%';
	canvasWrap.appendChild(canvas);

	root.appendChild(header);
	root.appendChild(canvasWrap);

	var chartInstance = null;
	var diagnostics = [];

	function safeDestroy() {
		try {
			if (chartInstance) {
				console.log('[ChartMain_debug] destroying chartInstance', chartInstance.id);
				try { chartInstance.destroy(); } catch(e) { console.warn('[ChartMain_debug] destroy failed', e); }
				chartInstance = null;
			}
			if (canvas && Chart && Chart.getChart) {
				var ex = Chart.getChart(canvas);
				if (ex) {
					console.log('[ChartMain_debug] destroying existing Chart.getChart', ex.id);
					try { ex.destroy(); } catch(e) { console.warn('[ChartMain_debug] destroy existing failed', e); }
				}
			}
		} catch (e) { console.warn('[ChartMain_debug] safeDestroy failed', e); }
	}

	function renderFromDto(dto) {
		console.log('[ChartMain_debug] renderFromDto called with dto:', dto);
		try {
			status.textContent = 'Строим график...';
			status.style.color = '#333';
			if (!dto) {
				safeDestroy();
				status.textContent = 'Ожидание данных...';
				status.style.color='crimson';
				console.debug('[ChartMain_debug] no dto');
				return;
			}

			var datasets = buildDatasets(dto.current || []);
			console.log('[ChartMain_debug] Built datasets:', datasets.length);

			var cfg = {
				type: 'line',
				data: { datasets: datasets },
				options: {
					responsive: true,
					maintainAspectRatio: false,
					interaction: { mode: 'point', intersect: false },
					scales: {
						x: {
							type: 'time',
							time: {
								tooltipFormat: 'HH:mm:ss dd.MM.yyyy',
								displayFormats: { hour: 'HH:mm', minute: 'HH:mm' }
							},
							title: { display: false, text: 'Время' },
							ticks: {
								autoSkip: true,
								maxRotation: 0,
								minRotation: 0,
								maxTicksLimit: 10
							}
						},
						y: { title: { display: true, text: 'Ток, А' } }
					},
					layout: { padding: { bottom: 40 } },
					plugins: {
						legend: { display: false },
						tooltip: { enabled: false },
						zoom: {
							zoom: { wheel: { enabled: true }, pinch: { enabled: false }, mode: 'x' },
							pan: { enabled: false, mode: 'x' }
						},
						annotation: {
							annotations: {},
							interaction: { mode: 'none' },
							drawTime: 'afterDraw',
							common: { label: {enabled: true}, display: true }
						}
					}
				}
			};

			cfg.plugins = cfg.plugins || [];
			cfg.plugins.push({
				id: 'edgeDates',
				afterDraw: function(chart) {
					try {
						var xScale = chart.scales && chart.scales.x;
						if (!xScale) return;
						var rawMin = (xScale && xScale.min != null) ? xScale.min : (chart.config && chart.config.options && chart.config.options.scales && chart.config.options.scales.x && chart.config.options.scales.x.min);
						var rawMax = (xScale && xScale.max != null) ? xScale.max : (chart.config && chart.config.options && chart.config.options.scales && chart.config.options.scales.x && chart.config.options.scales.x.max);
						if (rawMin == null || rawMax == null) return;
						var start = new Date(rawMin);
						var end = new Date(rawMax);
						if (!isFinite(start.getTime()) || !isFinite(end.getTime())) return;

						var ctx = chart.ctx;
						ctx.save();
						var pOpts = {};
						if (chart.options && chart.options.plugins && chart.options.plugins.edgeDates) pOpts = chart.options.plugins.edgeDates;
						var font = pOpts.font || '12px sans-serif';
						ctx.font = font;
						ctx.fillStyle = pOpts.color || '#333';
						var fmt = function(d) { return d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'short' }); };
						var offset = (typeof pOpts.offset === 'number') ? pOpts.offset : 30;
						var baseY = chart.chartArea.bottom + offset;

						var days = [];
						var sDate = new Date(start.getFullYear(), start.getMonth(), start.getDate());
						var eDate = new Date(end.getFullYear(), end.getMonth(), end.getDate());
						for (var d = new Date(sDate); d.getTime() <= eDate.getTime(); d.setDate(d.getDate() + 1)) {
							days.push(new Date(d));
						}

						var positions = days.map(function(d) { return { date: d, x: xScale.getPixelForValue(d) }; });

						var minSpacing = (typeof pOpts.minSpacing === 'number') ? pOpts.minSpacing : 36;
						var lastX = -Infinity;
						positions.forEach(function(p, idx) {
							var txt = fmt(p.date);
							var textWidth = ctx.measureText(txt).width;
							var px = p.x;
							if (px - lastX < minSpacing) {
								return;
							}
							if (idx === 0) ctx.textAlign = 'left';
							else if (idx === positions.length - 1) ctx.textAlign = 'right';
							else ctx.textAlign = 'center';

							var drawX = Math.max(chart.chartArea.left + 2, Math.min(chart.chartArea.right - 2, px));
							ctx.fillText(txt, drawX, baseY);
							lastX = px + textWidth / 2;
						});

						ctx.restore();
					} catch (e) {}
				}
			});

			cfg.options.plugins.annotation.annotations = buildAnnotations(dto.layers || {}, { current: chartInstance });
			console.log('[ChartMain_debug] Built annotations:', Object.keys(cfg.options.plugins.annotation.annotations).length);

			try {
				var xs = [];
				(dto.current || []).forEach(function(seg) {
					try {
						var s = new Date(seg.tStart).getTime();
						var e = new Date(seg.tEnd).getTime();
						if (isFinite(s)) xs.push(s);
						if (isFinite(e)) xs.push(e);
					} catch (ee) {}
				});
				cfg.options.scales = cfg.options.scales || {};
				cfg.options.scales.x = cfg.options.scales.x || {};
				if (xs.length > 0) {
					var min = new Date(Math.min.apply(null, xs)).toISOString();
					var max = new Date(Math.max.apply(null, xs)).toISOString();
					cfg.options.scales.x.min = min;
					cfg.options.scales.x.max = max;
					console.log('[ChartMain_debug] X-axis range:', min, 'to', max);
				} else if (dto.timeStart || dto.timeEnd) {
					if (dto.timeStart) cfg.options.scales.x.min = (typeof dto.timeStart === 'string') ? dto.timeStart : new Date(dto.timeStart).toISOString();
					if (dto.timeEnd) cfg.options.scales.x.max = (typeof dto.timeEnd === 'string') ? dto.timeEnd : new Date(dto.timeEnd).toISOString();
					console.log('[ChartMain_debug] X-axis from dto:', cfg.options.scales.x.min, 'to', cfg.options.scales.x.max);
				}
			} catch(e) { console.warn('[ChartMain_debug] apply x-axis window failed', e); }

			safeDestroy();
			if (!canvas.id) canvas.id = 'chart-canvas-' + Math.floor(Math.random()*100000);

			console.log('[ChartMain_debug] Creating Chart instance...');
			try {
				chartInstance = new Chart(canvas, cfg);
				console.log('[ChartMain_debug] Chart created successfully, id:', chartInstance.id);
			} catch (createErr) {
				console.error('[ChartMain_debug] failed to create chart', createErr);
				var msg = (createErr && createErr.message) ? String(createErr.message) : '';
				if (msg.indexOf('startsWith') >= 0) {
					console.warn('[ChartMain_debug] startsWith issue detected, retrying without annotations');
					try {
						var cfg2 = JSON.parse(JSON.stringify(cfg));
						if (cfg2.options && cfg2.options.plugins && cfg2.options.plugins.annotation) {
							cfg2.options.plugins.annotation.annotations = {};
						}
						chartInstance = new Chart(canvas, cfg2);
						console.log('[ChartMain_debug] Retry succeeded without annotations');
					} catch (retryErr) {
						console.error('[ChartMain_debug] retry without annotations failed', retryErr);
						throw createErr;
					}
				} else {
					throw createErr;
				}
			}

			status.textContent = 'Готово (' + (dto.current||[]).length + ' отрезков)';
			status.style.color='green';

			autoScaleY(chartInstance);

			try {
				if (chartInstance.options.plugins && chartInstance.options.plugins.zoom) {
					if (chartInstance.options.plugins.zoom.zoom && typeof chartInstance.options.plugins.zoom.zoom === 'object') {
						chartInstance.options.plugins.zoom.zoom.onZoom = function() { autoScaleY(chartInstance); };
					}
					if (chartInstance.options.plugins.zoom.pan && typeof chartInstance.options.plugins.zoom.pan === 'object') {
						chartInstance.options.plugins.zoom.pan.onPan = function() { autoScaleY(chartInstance); };
					}
				}
			} catch(e) {}

			(function attachDragPan() {
				if (!canvas) return;
				try { canvas.style.touchAction = 'none'; canvas.style.userSelect = 'none'; } catch(e) {}

				try {
					if (chartInstance && chartInstance._dragPanCleanup) {
						chartInstance._dragPanCleanup();
						chartInstance._dragPanCleanup = null;
					}
				} catch(e) {}

				var dragging = false;
				var startX = 0;
				var startMsMin = null;
				var startMsMax = null;

				function onPointerDown(ev) {
					if (ev.button !== 0) return;
					dragging = true;
					startX = ev.clientX;
					var xScale = chartInstance.scales && chartInstance.scales.x;
					try {
						startMsMin = (xScale && xScale.min != null) ? new Date(xScale.min).getTime() : null;
						startMsMax = (xScale && xScale.max != null) ? new Date(xScale.max).getTime() : null;
					} catch(e) { startMsMin = null; startMsMax = null; }
					try { canvas.setPointerCapture && canvas.setPointerCapture(ev.pointerId); } catch(e) {}
					try { canvas.style.cursor = 'grabbing'; } catch(e) {}
				}

				function onPointerMove(ev) {
					if (!dragging) return;
					if (!chartInstance) return;
					try {
						var xScale = chartInstance.scales && chartInstance.scales.x;
						if (!xScale || startMsMin == null || startMsMax == null) return;
						var rect = canvas.getBoundingClientRect();
						var timeRange = startMsMax - startMsMin;
						if (!isFinite(timeRange) || timeRange === 0) return;
						var pxPerMs = rect.width / timeRange;
						if (!isFinite(pxPerMs) || pxPerMs === 0) return;
						var dx = ev.clientX - startX;
						var dt = dx / pxPerMs;
						var newMinMs = Math.round(startMsMin - dt);
						var newMaxMs = Math.round(startMsMax - dt);
						chartInstance.options.scales.x.min = new Date(newMinMs).toISOString();
						chartInstance.options.scales.x.max = new Date(newMaxMs).toISOString();
						chartInstance.update('none');
					} catch (e) { console.warn('[ChartMain_debug] drag pan move failed', e); }
				}

				function onPointerUp(ev) {
					dragging = false;
					try { canvas.releasePointerCapture && canvas.releasePointerCapture(ev.pointerId); } catch(e) {}
					try { canvas.style.cursor = 'grab'; } catch(e) {}
				}

				canvas.addEventListener('pointerdown', onPointerDown);
				canvas.addEventListener('pointermove', onPointerMove);
				canvas.addEventListener('pointerup', onPointerUp);
				canvas.addEventListener('pointercancel', onPointerUp);

				chartInstance._dragPanCleanup = function() {
					try { canvas.removeEventListener('pointerdown', onPointerDown); } catch(e) {}
					try { canvas.removeEventListener('pointermove', onPointerMove); } catch(e) {}
					try { canvas.removeEventListener('pointerup', onPointerUp); } catch(e) {}
					try { canvas.removeEventListener('pointercancel', onPointerUp); } catch(e) {}
					try { canvas.style.touchAction = ''; canvas.style.userSelect = ''; canvas.style.cursor = ''; } catch(e) {}
				};
				try { canvas.style.cursor = 'grab'; } catch(e) {}
			})();
		} catch (err) {
			console.error('[ChartMain_debug] renderFromDto failed', err);
			status.textContent = 'Ошибка построения графика';
			status.style.color='crimson';
		}
	}

	var unsub = appsmith.onModelChange(function(model) {
		try { renderFromDto(model); } catch(e) { console.error('[ChartMain_debug] onModelChange error', e); }
	});

	ensureChartLoaded(diagnostics).then(function() {
		console.log('[ChartMain_debug] Chart libraries loaded successfully');
		try { renderFromDto(appsmith.model || null); } catch(e) { console.error('[ChartMain_debug] initial render error', e); }
	}).catch(function(e) {
		console.error('[ChartMain_debug] Chart libraries load failed', e);
		status.textContent = 'Ошибка загрузки библиотек';
		status.style.color='crimson';
	});

	return function() {
		try { unsub && unsub(); } catch(e) {}
		safeDestroy();
	};
}

appsmith.onReady(function() {
	console.log('[ChartMain_debug] appsmith.onReady fired');
	mountWidget();
});

console.log('[ChartMain_debug] Script loaded completely');
