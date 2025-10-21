// ChartMain - pure DOM widget (no JSX, no imports) for Appsmith
// Loads UMD Chart.js + date adapter + plugins dynamically and renders into #root
let Chart, annotationPlugin, zoomPlugin;
function loadScript(url, globalName) {
  return new Promise(function(resolve, reject) {
	if (globalName && window[globalName]) return resolve(window[globalName]);
	if (document.querySelector('script[data-src="' + url + '"]')) return resolve(true);
	const s = document.createElement('script');
	s.setAttribute('data-src', url);
	s.src = url;
	s.async = true;
	s.onload = function() { resolve(globalName ? window[globalName] : true); };
	s.onerror = function(e) { reject(new Error('Failed to load ' + url)); };
	document.head.appendChild(s);
  });
}

async function ensureChartLoaded(diagnostics) {
  // Only UMD path: Appsmith's parser may not support dynamic ESM imports in widget field
  try {
	diagnostics && diagnostics.push('loading chart.umd');
	await loadScript('https://cdn.jsdelivr.net/npm/chart.js/dist/chart.umd.min.js', 'Chart');
	diagnostics && diagnostics.push('loading date-adapter');
	await loadScript('https://cdn.jsdelivr.net/npm/chartjs-adapter-date-fns/dist/chartjs-adapter-date-fns.bundle.min.js');
	diagnostics && diagnostics.push('loading annotation');
	await loadScript('https://cdn.jsdelivr.net/npm/chartjs-plugin-annotation@2.1.1/dist/chartjs-plugin-annotation.min.js', 'ChartAnnotation');
	diagnostics && diagnostics.push('loading zoom');
	await loadScript('https://cdn.jsdelivr.net/npm/chartjs-plugin-zoom@2.0.1/dist/chartjs-plugin-zoom.min.js', 'ChartZoom');

	Chart = window.Chart || (window.chartjs && window.chartjs.Chart);
	annotationPlugin = window.ChartAnnotation || (window.Chart && window.Chart.annotation) || window.Annotation;
	zoomPlugin = window.ChartZoom || (window.Chart && window.Chart.zoom);
	if (!Chart) throw new Error('Chart not found after UMD load');
	try { Chart.register(annotationPlugin, zoomPlugin); } catch (e) { /* ignore */ }
	return true;
  } catch (e) {
	console.error('ensureChartLoaded failed', e);
	throw e;
  }
}

function buildDatasets(currentArr) {
	const sets = [];
	if (!Array.isArray(currentArr)) return sets;
	const toISO = function(t) {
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
				const tx = toISO(t);
				sets.push({
					data: [{ x: tx, y: 0 }, { x: tx, y: p.value }],
					borderColor: '#15396a', borderWidth: 1, pointRadius: 0, fill: false, showLine: true
				});
			});
		} catch (e) {
			console.warn('bad current element', p, e);
		}
	});
	return sets;
}

function buildAnnotations(layers, chartRef) {
	const anns = {};
	if (!layers) return anns;
	const toISO = function(t) {
	  if (t === null || t === undefined) return t;
	  if (typeof t === 'string') return t;
	  if (typeof t === 'number') return new Date(t).toISOString();
	  if (t instanceof Date) return t.toISOString();
	  try { return new Date(t).toISOString(); } catch (e) { return t; }
	};
	Object.entries(layers).forEach(function(entry) {
		var type = entry[0];
		var items = entry[1];
		if (!Array.isArray(items)) return;
		items.forEach(function(it, i) {
			const id = type + '_' + i;
			const xMid = (function() {
				try {
					const s = new Date(it.tStart).getTime();
					const e = new Date(it.tEnd).getTime();
					return new Date((s + e) / 2).toISOString();
				} catch (e) { return toISO(it.tStart); }
			})();
			const getY = function(factor) { return function() {
				var ch = chartRef.current;
				if (!ch) return 1;
				var ymax = (ch.scales && ch.scales.y && ch.scales.y.max != null) ? ch.scales.y.max : 1;
				return (ymax) * factor;
			}; };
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
		const isVert = Array.isArray(ds.data) && ds.data.length === 2 && ds.data[0].y === 0;
		if (isVert) return;
		ds.data.forEach(function(p) {
			try {
				const px = new Date(p.x).getTime();
				if ((xMin === undefined || px >= new Date(xMin).getTime()) && (xMax === undefined || px <= new Date(xMax).getTime())) {
					yMin = Math.min(yMin, p.y);
					yMax = Math.max(yMax, p.y);
				}
			} catch (e) { /* ignore */ }
		});
	});
	if (!isFinite(yMin)) return;
	const range = yMax - yMin;
	const newMin = Math.max(0, yMin - range*0.10);
	const newMax = yMax + range*0.30;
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

// Plain DOM-based chart widget
function mountWidget() {
	const root = document.getElementById('root');
	if (!root) return console.error('Root element not found');
	root.innerHTML = '';

	const header = document.createElement('div');
	header.style.display = 'flex';
	header.style.alignItems = 'center';
	header.style.gap = '8px';
	const title = document.createElement('div'); title.style.fontWeight = '700'; title.textContent = 'График тока';
	const status = document.createElement('div'); status.style.marginLeft = '8px'; status.style.color = 'crimson'; status.textContent = 'Инициализация...';
	header.appendChild(title); header.appendChild(status);

	const canvasWrap = document.createElement('div'); canvasWrap.style.height = '300px'; canvasWrap.style.marginTop = '8px';
	const canvas = document.createElement('canvas'); canvas.style.width = '100%'; canvas.style.height = '100%';
	canvasWrap.appendChild(canvas);

	// diagBox removed: hide on-screen diagnostic messages (developers can use console)
	root.appendChild(header); root.appendChild(canvasWrap);

	let chartInstance = null;
	const diagnostics = [];

	function safeDestroy() {
		try {
			if (chartInstance) {
				console.log('destroying chartInstance', chartInstance.id);
				try { chartInstance.destroy(); } catch(e) { console.warn('destroy failed', e); }
				chartInstance = null;
			}
			if (canvas && Chart && Chart.getChart) {
				const ex = Chart.getChart(canvas);
				if (ex) { console.log('destroying existing Chart.getChart', ex.id); try { ex.destroy(); } catch(e) { console.warn('destroy existing failed', e); } }
			}
		} catch (e) { console.warn('safeDestroy failed', e); }
	}

	async function renderFromDto(dto) {
		try {
				// reset previous diagnostics / error state and indicate build start
				status.textContent = 'Строим график...'; status.style.color = '#333';
				if (!dto) { safeDestroy(); status.textContent = 'Ожидание данных...'; status.style.color='crimson'; console.debug('no dto'); return; }

			// build datasets and cfg
			const datasets = buildDatasets(dto.current || []);
			const cfg = {
				type: 'line',
				data: { datasets },
				options: {
					responsive: true,
					maintainAspectRatio: false,
					interaction: { mode: 'point', intersect: false },
					scales: {
							x: {
								type: 'time',
								time: {
									// use 24-hour format for labels to save space (e.g. 17:00 instead of 5:00 pm)
									tooltipFormat: 'HH:mm:ss dd.MM.yyyy',
									displayFormats: { hour: 'HH:mm', minute: 'HH:mm' }
								},
								title: { display: false, text: 'Время' },
								ticks: {
									// try to avoid diagonal labels: keep horizontal and reduce density
									autoSkip: true,
									maxRotation: 0,
									minRotation: 0,
									// limit number of ticks; may be adjusted from Appsmith if needed
									maxTicksLimit: 10
								}
							},
							y: { title: { display: true, text: 'Ток, А' } }
						},
					// reserve extra bottom padding for edgeDates plugin (default offset 30 + margin)
					layout: { padding: { bottom: 40 } },
					plugins: {
						legend: { display: false },
						tooltip: { enabled: false },
						// keep wheel zoom on X only; disable plugin pan because we'll implement custom left-button drag pan
						// structured for chartjs-plugin-zoom: nested `zoom` object with mode:'x'
						zoom: { zoom: { wheel: { enabled: true }, pinch: { enabled: false }, mode: 'x' }, pan: { enabled: false, mode: 'x' } },
						annotation: { annotations: {}, interaction: { mode: 'none' }, drawTime:'afterDraw', common: { label:{enabled:true}, display:true } }
					}
					}
				};

					// Plugin: draw left/right edge dates under the x-axis (replaces axis title)
					// We'll push a per-chart plugin so no global registration required
					cfg.plugins = cfg.plugins || [];
					cfg.plugins.push({
						id: 'edgeDates',
						afterDraw: function(chart) {
							try {
								const xScale = chart.scales && chart.scales.x;
								if (!xScale) return;
								var rawMin = (xScale && xScale.min != null) ? xScale.min : (chart.config && chart.config.options && chart.config.options.scales && chart.config.options.scales.x && chart.config.options.scales.x.min);
								var rawMax = (xScale && xScale.max != null) ? xScale.max : (chart.config && chart.config.options && chart.config.options.scales && chart.config.options.scales.x && chart.config.options.scales.x.max);
								if (rawMin == null || rawMax == null) return;
								const start = new Date(rawMin);
								const end = new Date(rawMax);
								if (!isFinite(start.getTime()) || !isFinite(end.getTime())) return;

								const ctx = chart.ctx;
								ctx.save();
								var pOpts = {};
								if (chart.options && chart.options.plugins && chart.options.plugins.edgeDates) pOpts = chart.options.plugins.edgeDates;
								const font = pOpts.font || '12px sans-serif';
								ctx.font = font;
								ctx.fillStyle = pOpts.color || '#333';
								const fmt = function(d) { return d.toLocaleDateString('ru-RU', { day: 'numeric', month: 'short' }); };
								var leftX = xScale.left;
								var rightX = xScale.right;
								const offset = (typeof pOpts.offset === 'number') ? pOpts.offset : 30;
								const baseY = chart.chartArea.bottom + offset;

								const days = [];
								const sDate = new Date(start.getFullYear(), start.getMonth(), start.getDate());
								const eDate = new Date(end.getFullYear(), end.getMonth(), end.getDate());
								for (var d = new Date(sDate); d.getTime() <= eDate.getTime(); d.setDate(d.getDate() + 1)) {
									days.push(new Date(d));
								}

								const positions = days.map(function(d) { return { date: d, x: xScale.getPixelForValue(d) }; });

								const minSpacing = (typeof pOpts.minSpacing === 'number') ? pOpts.minSpacing : 36;
								var lastX = -Infinity;
								positions.forEach(function(p, idx) {
									const txt = fmt(p.date);
									const textWidth = ctx.measureText(txt).width;
									const px = p.x;
									if (px - lastX < minSpacing) {
										return;
									}
									if (idx === 0) ctx.textAlign = 'left';
									else if (idx === positions.length - 1) ctx.textAlign = 'right';
									else ctx.textAlign = 'center';

									const drawX = Math.max(chart.chartArea.left + 2, Math.min(chart.chartArea.right - 2, px));
									ctx.fillText(txt, drawX, baseY);
									lastX = px + textWidth / 2;
								});

								ctx.restore();
							} catch (e) {}
						}
					});
					cfg.options.plugins.annotation.annotations = buildAnnotations(dto.layers || {}, { current: chartInstance });

					// choose x-axis range:
					// prefer tight data extent (min/max from dto.current) so chart zooms to actual data range
					// fallback to dto.timeStart/timeEnd only when there are no data points
					try {
						const xs = [];
						(dto.current || []).forEach(function(seg) {
							try {
								const s = new Date(seg.tStart).getTime();
								const e = new Date(seg.tEnd).getTime();
								if (isFinite(s)) xs.push(s);
								if (isFinite(e)) xs.push(e);
							} catch (ee) {}
						});
						cfg.options.scales = cfg.options.scales || {};
						cfg.options.scales.x = cfg.options.scales.x || {};
						if (xs.length > 0) {
							const min = new Date(Math.min.apply(null, xs)).toISOString();
							const max = new Date(Math.max.apply(null, xs)).toISOString();
							cfg.options.scales.x.min = min;
							cfg.options.scales.x.max = max;
							diagnostics.push('applied data extent to x-axis');
						} else if (dto.timeStart || dto.timeEnd) {
							if (dto.timeStart) cfg.options.scales.x.min = (typeof dto.timeStart === 'string') ? dto.timeStart : new Date(dto.timeStart).toISOString();
							if (dto.timeEnd)   cfg.options.scales.x.max = (typeof dto.timeEnd === 'string') ? dto.timeEnd : new Date(dto.timeEnd).toISOString();
							diagnostics.push('applied dto.timeStart/timeEnd to x-axis (fallback)');
						}
					} catch(e) { console.warn('apply x-axis window failed', e); }

					try { console.log('DTO for chart:', dto); } catch (e) {}
					diagnostics.push('dto.current=' + (dto.current||[]).length + ', layers=' + Object.keys(dto.layers||{}).map(function(k) { return k + ':' + (dto.layers[k]||[]).length; }).join(','));
					console.debug('diagnostics:', diagnostics.join(' > '));

					safeDestroy();
					if (!canvas.id) canvas.id = 'chart-canvas-' + Math.floor(Math.random()*100000);

								// Diagnostic: scan cfg for suspicious date-like values (non-string/non-number)
								function describeVal(v) {
									try {
										return { type: typeof v, ctor: v && v.constructor ? v.constructor.name : null, repr: (typeof v === 'string' ? v : (typeof v === 'number' ? String(v) : String(Object.prototype.toString.call(v)))) };
									} catch (e) { return { type: typeof v, repr: String(v) } }
								}
								function validateDates(cfg) {
									try {
										(cfg.data && cfg.data.datasets || []).forEach(function(ds, di) {
											(ds.data || []).forEach(function(pt, pi) {
												const x = pt && pt.x;
												if (x !== null && x !== undefined && typeof x !== 'string' && typeof x !== 'number') {
													console.warn('validateDates: dataset[' + di + '].data[' + pi + '].x is not string/number', describeVal(x));
												}
											});
										});
										// scales x min/max
										const smin = cfg.options && cfg.options.scales && cfg.options.scales.x && cfg.options.scales.x.min;
										const smax = cfg.options && cfg.options.scales && cfg.options.scales.x && cfg.options.scales.x.max;
										if (smin != null && typeof smin !== 'string' && typeof smin !== 'number') console.warn('validateDates: scales.x.min not string/number', describeVal(smin));
										if (smax != null && typeof smax !== 'string' && typeof smax !== 'number') console.warn('validateDates: scales.x.max not string/number', describeVal(smax));
										const anns = cfg.options && cfg.options.plugins && cfg.options.plugins.annotation && cfg.options.plugins.annotation.annotations;
										if (anns) {
											Object.keys(anns).forEach(function(k) {
												const a = anns[k];
												['xMin','xMax','xValue'].forEach(function(field) {
													const v = a && a[field];
													if (v != null && typeof v !== 'string' && typeof v !== 'number' && typeof v !== 'function') {
														console.warn('validateDates: annotation ' + k + '.' + field + ' not string/number/function', describeVal(v));
													}
												});
											});
										}
									} catch (e) { console.error('validateDates failed', e); }
								}
								try {
									// sanitize known date fields to strings to avoid adapter/scriptable errors
									function toIsoSafe(v, path) {
										try {
											if (v == null) return v;
											if (typeof v === 'string' || typeof v === 'number') return v;
											if (v instanceof Date) return v.toISOString();
											if (typeof v === 'object' && typeof v.getTime === 'function') return new Date(v.getTime()).toISOString();
											if (typeof v === 'object' && typeof v.toISOString === 'function') return v.toISOString();
											// unknown object — coerce to null to avoid Chart.js internals calling string methods on it
											try { console.warn('sanitizeDates: coercing non-date value to null at', path || '(unknown)', { type: typeof v, ctor: v && v.constructor ? v.constructor.name : null }); } catch (ee) {}
											return null;
										} catch (e) { return null; }
									}
									function sanitizeDates(cfg) {
										try {
											(cfg.data && cfg.data.datasets || []).forEach(function(ds, dIdx) {
												(ds.data || []).forEach(function(pt, pIdx) {
													if (!pt) return;
													try { pt.x = toIsoSafe(pt.x, 'data.datasets[' + dIdx + '].data[' + pIdx + '].x'); } catch (e) {}
												});
											});
											// scales x min/max
											if (cfg.options && cfg.options.scales && cfg.options.scales.x) {
												try { cfg.options.scales.x.min = toIsoSafe(cfg.options.scales.x.min, 'options.scales.x.min'); } catch(e) {}
												try { cfg.options.scales.x.max = toIsoSafe(cfg.options.scales.x.max, 'options.scales.x.max'); } catch(e) {}
											}
											const anns = cfg.options && cfg.options.plugins && cfg.options.plugins.annotation && cfg.options.plugins.annotation.annotations;
											if (anns) {
												Object.keys(anns).forEach(function(k) {
													const a = anns[k];
													if (!a) return;
													['xMin','xMax','xValue'].forEach(function(field) {
														const v = a[field];
														if (typeof v === 'function') return;
														try {
															const nv = toIsoSafe(v, 'options.plugins.annotation.annotations.' + k + '.' + field);
															a[field] = nv;
														} catch (e) {}
													});
												});
											}
										} catch (e) { console.error('sanitizeDates failed', e); }
									}
									sanitizeDates(cfg);
									validateDates(cfg);
								} catch (e) { console.error('validateDates error', e); }
					// debug: show truncated config in console
					try { console.log('Chart config preview', {datasets: cfg.data.datasets.length, annotations: Object.keys(cfg.options.plugins.annotation.annotations||{}).length}); } catch (e) {}
					try {
					chartInstance = new Chart(canvas, cfg);
					} catch (createErr) {
						console.error('failed to create chart', createErr);
						// if it's the startsWith issue, try again without annotations
						const msg = (createErr && createErr.message) ? String(createErr.message) : '';
						if (msg.includes('startsWith')) {
							diagnostics.push('chart create failed: startsWith — retry without annotations');
							try {
								const cfg2 = JSON.parse(JSON.stringify(cfg));
								if (cfg2.options && cfg2.options.plugins && cfg2.options.plugins.annotation) cfg2.options.plugins.annotation.annotations = {};
								chartInstance = new Chart(canvas, cfg2);
								diagnostics.push('retry succeeded without annotations');
							} catch (retryErr) {
								console.error('retry without annotations failed', retryErr);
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

			// Add left-button drag pan (horizontal only)
			// We'll implement a simple pointer-based pan that shifts x.min/x.max by delta
			(function attachDragPan() {
				if (!canvas) return;
				// ensure canvas allows pointer gestures (prevent default touch action)
				try { canvas.style.touchAction = 'none'; canvas.style.userSelect = 'none'; } catch(e) {}

				// remove previous listeners if any
				try { if (chartInstance && chartInstance._dragPanCleanup) { chartInstance._dragPanCleanup(); chartInstance._dragPanCleanup = null; } } catch(e) {}

				let dragging = false;
				let startX = 0;
				let startMsMin = null;
				let startMsMax = null;

					function onPointerDown(ev) {
					// only left-button primary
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
						const timeRange = startMsMax - startMsMin;
						if (!isFinite(timeRange) || timeRange === 0) return;
						const pxPerMs = rect.width / timeRange;
						if (!isFinite(pxPerMs) || pxPerMs === 0) return;
						const dx = ev.clientX - startX; // pixels moved
						const dt = dx / pxPerMs; // milliseconds (positive dx moves right -> we pan left in time)
						const newMinMs = Math.round(startMsMin - dt);
						const newMaxMs = Math.round(startMsMax - dt);
						chartInstance.options.scales.x.min = new Date(newMinMs).toISOString();
						chartInstance.options.scales.x.max = new Date(newMaxMs).toISOString();
						chartInstance.update('none');
					} catch (e) { console.warn('drag pan move failed', e); }
				}

					function onPointerUp(ev) {
					dragging = false;
					try { canvas.releasePointerCapture && canvas.releasePointerCapture(ev.pointerId); } catch(e) {}
					try { canvas.style.cursor = 'grab'; } catch(e) {}
				}

				// attach
				canvas.addEventListener('pointerdown', onPointerDown);
				// attach move/up to canvas to avoid interference; listen for cancel on canvas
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
			console.error('failed to create chart', err);
			status.textContent = 'Ошибка построения графика'; status.style.color='crimson';
			// keep error in console for developers; do not show on UI
		}
	}

	const unsub = appsmith.onModelChange(function(model) {
		try { renderFromDto(model); } catch(e) { console.error(e); }
	});

	ensureChartLoaded(diagnostics).then(function() {
		diagnostics.push('chart libs loaded');
		console.debug('diagnostics:', diagnostics.join(' > '));
		try { renderFromDto(appsmith.model || null); } catch(e) { console.error(e); }
	}).catch(function(e) {
		console.error('Chart libraries load failed', e);
		status.textContent = 'Ошибка загрузки библиотек'; status.style.color='crimson';
		console.error('Diag load error: ' + String(e));
	});

	return function() {
		try { unsub && unsub(); } catch(e) {}
		safeDestroy();
	};
}

appsmith.onReady(function() { mountWidget(); });