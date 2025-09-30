// текстовая статистика, рисует простую табличку
class StatsPanel {
  constructor(containerId) {
    this.node = document.getElementById(containerId);
  }

  render(stats) {
    if (!stats || !Object.keys(stats).length) {
      this.node.innerHTML = '<p class="placeholder">Нет данных для статистики</p>';
      return;
    }
    let rows = '';
    for (const [label, val] of Object.entries(stats))
      rows += `<tr><td>${label}</td><td><b>${val}</b></td></tr>`;
    this.node.innerHTML = `
      <table class="stats-table">
        <tbody>${rows}</tbody>
      </table>`;
  }
}