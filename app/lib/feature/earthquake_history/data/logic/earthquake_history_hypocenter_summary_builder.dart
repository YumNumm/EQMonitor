import 'package:collection/collection.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/earthquake_catalog_hypocenter_order.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_depth.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_magnitude.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_type.dart';

typedef EarthquakeHistoryHypocenterSummary = ({
  String title,
  List<String> chips,
  String? subtitle,
});

class const EarthquakeHistoryHypocenterSummaryBuilder() {
  EarthquakeHistoryHypocenterSummary? build({
    required Earthquake earthquake,
    required bool showingDb,
    required int? index,
  }) => showingDb ? _fromCatalog(earthquake, index) : _fromTelegram(earthquake);

  EarthquakeHistoryHypocenterSummary? _fromTelegram(Earthquake earthquake) {
    final hypocenter = earthquake.hypocenter;
    if (hypocenter == null) {
      return null;
    }
    final type = earthquake.earthquakeType ?? EarthquakeType.normal;
    final onlyKnown = type != EarthquakeType.normal;
    final magnitude = switch (hypocenter.magnitude) {
      EarthquakeMagnitudeValue(:final value) => 'M${value.toStringAsFixed(1)}',
      EarthquakeMagnitudeOverM8() => 'M8超',
      EarthquakeMagnitudeUnknown() => onlyKnown ? null : 'M不明',
    };
    final depth = switch (hypocenter.depth) {
      EarthquakeDepthShallow() => '深さ ごく浅い',
      EarthquakeDepthValue(:final value) => '深さ ${value}km',
      EarthquakeDepthOver700km() => '深さ 700km 以上',
      EarthquakeDepthUnknown() => onlyKnown ? null : '深さ 不明',
    };
    final detailedName = hypocenter.detailedName?.replaceAll('、', ' ');
    return (
      title: hypocenter.name ?? (type == .volcano ? '火山の噴火' : '震源不明'),
      chips: [?magnitude, ?depth],
      subtitle: type == .volcano
          ? [?detailedName, '大規模な火山の噴火'].join(' ')
          : detailedName,
    );
  }

  EarthquakeHistoryHypocenterSummary? _fromCatalog(
    Earthquake earthquake,
    int? index,
  ) {
    final hypocenters = const EarthquakeCatalogHypocenterOrder().sort(
      earthquake.catalog?.hypocenters ?? const [],
    );
    final hypocenter = index == null
        ? hypocenters.firstWhereOrNull(
            (hypocenter) =>
                hypocenter.latitude != null && hypocenter.longitude != null,
          )
        : hypocenters.elementAtOrNull(index - 1);
    if (hypocenter == null) {
      return null;
    }
    final magnitude = hypocenter.magnitudes.firstOrNull;
    return (
      title: hypocenter.epicenterName,
      chips: [
        switch (magnitude) {
          final magnitude? => 'M${magnitude.value.toStringAsFixed(1)}',
          null => 'M不明',
        },
        if (hypocenter.depthKm case final depth?)
          '深さ ${depth.toStringAsFixed(0)}km',
      ],
      subtitle: magnitude?.typeLabel,
    );
  }
}
