import 'package:collection/collection.dart';
import 'package:eqmonitor/feature/home/data/provider/kyoshin_monitor_points_provider.dart';
import 'package:eqmonitor/feature/map/ui/map_anchored_tooltip.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const KyoshinMonitorStationTooltip({
  required final String name,
  super.key,
}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final station = ref.watch(
      homeKyoshinMonitorObservationFeaturesProvider.select(
        (features) => features
            .map(KyoshinMonitorStationSnapshot.fromFeature)
            .nonNulls
            .firstWhereOrNull((station) => station.name == name),
      ),
    );
    if (station == null) {
      return const SizedBox.shrink();
    }
    final colorTheme = Theme.of(context).colorScheme;

    return MapAnchoredTooltip(
      point: station.point,
      leading: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: station.color,
            border: Border.all(color: colorTheme.outline),
          ),
        ),
      ],
      title: station.name,
      subtitle: switch (station) {
        KyoshinMonitorStationSnapshot(lost: true) => '欠測',
        KyoshinMonitorStationSnapshot(:final intensity?) =>
          'リアルタイム震度 ${intensity.toStringAsFixed(1)}',
        _ => null,
      },
    );
  }
}

class const KyoshinMonitorStationSnapshot({
  required final String name,
  required final Geographic point,
  required final bool lost,
  required final double? intensity,
  required final Color? color,
}) {
  static KyoshinMonitorStationSnapshot? fromFeature(Object? feature) =>
      switch (feature) {
        {
          'geometry': {
            'coordinates': [final num lon, final num lat, ...],
          },
          'properties': {'name': final String name} && final Map properties,
        } =>
          KyoshinMonitorStationSnapshot(
            name: name,
            point: Geographic(lon: lon.toDouble(), lat: lat.toDouble()),
            lost: properties['lost'] == true,
            intensity: switch (properties) {
              {'lost': true} => null,
              {'intensity': final num value} => value.toDouble(),
              _ => null,
            },
            color: switch (properties) {
              {'lost': true} => null,
              {'color': final String hex} => _parseColor(hex),
              _ => null,
            },
          ),
        _ => null,
      };

  static Color? _parseColor(String hex) =>
      switch (int.tryParse(hex.replaceFirst('#', ''), radix: 16)) {
        final rgb? => Color(0xFF000000 | rgb),
        null => null,
      };

  @override
  bool operator ==(Object other) =>
      other is KyoshinMonitorStationSnapshot &&
      other.name == name &&
      other.point == point &&
      other.lost == lost &&
      other.intensity == intensity &&
      other.color == color;

  @override
  int get hashCode => Object.hash(name, point, lost, intensity, color);
}
