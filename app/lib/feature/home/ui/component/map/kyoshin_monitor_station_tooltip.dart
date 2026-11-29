import 'package:collection/collection.dart';
import 'package:eqmonitor/feature/home/data/provider/kyoshin_monitor_points_provider.dart';
import 'package:eqmonitor/feature/map/ui/map_anchored_tooltip.dart';
import 'package:eqmonitor/feature/parameter/data/logic/earthquake_parameter_location_resolver.dart';
import 'package:eqmonitor/feature/parameter/data/model/parameter.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const KyoshinMonitorStationTooltip({
  required final String name,
  required final Geographic point,
  super.key,
}) extends ConsumerWidget {
  static const _locationResolver = EarthquakeParameterLocationResolver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final station = ref.watch(
      homeKyoshinMonitorObservationFeaturesProvider.select(
        (features) => minBy(
          features
              .map(KyoshinMonitorStationSnapshot.fromFeature)
              .nonNulls
              .where((station) => station.name == name),
          (station) =>
              (station.point.lat - point.lat).abs() +
              (station.point.lon - point.lon).abs(),
        ),
      ),
    );
    if (station == null) {
      return const SizedBox.shrink();
    }
    final parameters = ref.watch(parameterSetProvider).value;
    final observationPoint = minBy(
      parameters?.kyoshinObservationPoints.points.where(
            (point) => point.name == station.name,
          ) ??
          const <KyoshinObservationPoint>[],
      (point) =>
          (point.location.lat - station.point.lat).abs() +
          (point.location.lon - station.point.lon).abs(),
    );
    final location = switch (observationPoint?.regionCode) {
      final regionCode? => _locationResolver.regionLocation(
        prefectures: parameters?.earthquake.prefectures ?? const [],
        regionCode: regionCode,
      ),
      null => null,
    };

    return MapAnchoredTooltip(
      point: station.point,
      leading: const [],
      title: station.name,
      chips: [
        ?switch ((observationPoint?.type, observationPoint?.sourceType)) {
          (KyoshinObservationPointType.kNet, _) || (_, 'k_NET') => 'K-NET',
          (KyoshinObservationPointType.kikNet, _) ||
          (_, 'kiK_net') => 'KiK-net',
          _ => null,
        },
      ],
      subtitle: switch (location) {
        (:final prefecture, :final region) => '$prefecture $region',
        null => null,
      },
    );
  }
}

class const KyoshinMonitorStationSnapshot({
  required final String name,
  required final Geographic point,
}) {
  static KyoshinMonitorStationSnapshot? fromFeature(Object? feature) =>
      switch (feature) {
        {
          'geometry': {
            'coordinates': [final num lon, final num lat, ...],
          },
          'properties': {'name': final String name},
        } =>
          KyoshinMonitorStationSnapshot(
            name: name,
            point: Geographic(lon: lon.toDouble(), lat: lat.toDouble()),
          ),
        _ => null,
      };

  @override
  bool operator ==(Object other) =>
      other is KyoshinMonitorStationSnapshot &&
      other.name == name &&
      other.point == point;

  @override
  int get hashCode => Object.hash(name, point);
}
