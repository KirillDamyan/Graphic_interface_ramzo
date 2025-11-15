// WorkerStatsLogic JSObject для Appsmith
// Логика загрузки и отображения статистики работника

export default {
  /**
   * Загружает статистику для выбранного работника
   */
  loadStats() {
    const workerId = WorkerSelect.selectedOptionValue;
    const period = StatsPeriodSelect.selectedOptionValue || 'day';

    if (!workerId) {
      showAlert("Выберите работника для анализа", "warning");
      return;
    }

    console.log("🚀 Запуск запроса статистики:", { workerId, period });

    // Запускаем REST-запрос
    GetWorkerStats.run(
      () => {
        const data = GetWorkerStats.data;
        console.log("📊 Получены данные статистики:", data);
        
        // Обновляем модель виджета
        storeValue("workerStatsModel", data);
        showAlert("Статистика обновлена", "success");
      },
      (err) => {
        console.error("❌ Ошибка запроса статистики:", err);
        showAlert("Ошибка загрузки статистики", "error");
      },
      { worker_id: workerId, period: period }
    );
  },

  /**
   * Форматирует время в читаемый вид
   */
  formatTime(seconds) {
    if (!seconds || seconds === 0) return "0 ч";
    const hours = Math.floor(seconds / 3600);
    const mins = Math.floor((seconds % 3600) / 60);
    
    if (hours > 0 && mins > 0) {
      return hours + " ч " + mins + " мин";
    } else if (hours > 0) {
      return hours + " ч";
    } else {
      return mins + " мин";
    }
  },

  /**
   * Получает текущие данные статистики
   */
  getCurrentStats() {
    return appsmith.store.workerStatsModel || null;
  },

  /**
   * Рассчитывает процент от общего времени авторизации
   */
  calculatePercent(timeSeconds, totalAuthSeconds) {
    if (!totalAuthSeconds || totalAuthSeconds === 0) return 0;
    return Math.round((timeSeconds / totalAuthSeconds) * 100);
  }
};
