import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/feature/eew/data/model/eew_telegram_item.dart';

typedef EewRegionForecast = ({
  JmaIntensity intensity,
  bool intensityIsOver,
  bool isPlum,
  bool isWarning,
  DateTime? arrivalTime,
  bool isArrived,
});

class const EewRegionForecastResolver() {
  bool hasForecast(List<EewTelegramItem> eews) => eews.any(
    (eew) =>
        !eew.isCanceled && (eew.forecastIntensity?.regions.isNotEmpty ?? false),
  );

  EewRegionForecast? resolve({
    required List<EewTelegramItem> eews,
    required String regionCode,
  }) {
    EewRegionForecast? best;
    for (final eew in eews) {
      if (eew.isCanceled) {
        continue;
      }
      for (final region
          in eew.forecastIntensity?.regions ??
              const <EewForecastRegionInfo>[]) {
        if (region.code != regionCode) {
          continue;
        }
        final isPlum = eew.isPlum || region.isPlum;
        final candidate = (
          intensity: region.intensity,
          intensityIsOver: region.intensityIsOver,
          isPlum: isPlum,
          isWarning: region.isWarning,
          arrivalTime: region.isArrived || isPlum ? null : region.arrivalTime,
          isArrived: region.isArrived,
        );
        if (best == null || _isPreferred(candidate, best)) {
          best = candidate;
        }
      }
    }
    return best;
  }

  String intensityText(EewRegionForecast forecast) =>
      '予想震度 ${forecast.intensity.label}'
      '${forecast.intensityIsOver ? '程度以上' : ''}';

  String? arrivalStatusText(
    EewRegionForecast forecast, {
    required DateTime? now,
  }) {
    if (forecast.isPlum) {
      return 'すぐに到達';
    }
    if (forecast.isArrived) {
      return '既に到達と予想';
    }
    final arrivalTime = forecast.arrivalTime;
    if (arrivalTime != null && now != null && !arrivalTime.isAfter(now)) {
      return '既に到達と予想';
    }
    return null;
  }

  bool _isPreferred(EewRegionForecast candidate, EewRegionForecast current) {
    final order = candidate.intensity.orderIndex.compareTo(
      current.intensity.orderIndex,
    );
    if (order != 0) {
      return order > 0;
    }
    return switch ((_arrivalRank(candidate), _arrivalRank(current))) {
      (final a?, final b?) => a.isBefore(b),
      (_?, null) => true,
      _ => false,
    };
  }

  DateTime? _arrivalRank(EewRegionForecast forecast) =>
      forecast.isArrived || forecast.isPlum
      ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
      : forecast.arrivalTime;
}
