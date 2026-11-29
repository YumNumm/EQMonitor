import 'package:collection/collection.dart';
import 'package:eqmonitor/feature/eew/data/eew_alive_telegram.dart';
import 'package:eqmonitor/feature/eew/data/logic/eew_region_forecast_resolver.dart';
import 'package:eqmonitor/feature/home/data/model/home_map_selection.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/kyoshin_monitor_observation_layer.dart';
import 'package:eqmonitor/feature/location/data/nearest_jma_feature.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:lat_lng/lat_lng.dart' as lat_lng;
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_map_selection_action.g.dart';

@Riverpod(keepAlive: true)
HomeMapSelectionAction homeMapSelectionAction(Ref ref) =>
    HomeMapSelectionAction();

class HomeMapSelectionAction() {
  static const _kmoniHitRadius = 8.0;
  static const _eewForecastResolver = EewRegionForecastResolver();

  var _sequence = 0;

  void cancelPending() => _sequence++;

  Future<void> handleTap({
    required WidgetRef ref,
    required MapController controller,
    required MapEventClick event,
    required HomeMapSelection? current,
    required ValueChanged<HomeMapSelection?> onSelected,
  }) async {
    final sequence = ++_sequence;
    final next = await _resolve(ref, controller, event);
    if (sequence != _sequence) {
      return;
    }
    onSelected(next != null && next != current ? next : null);
  }

  Future<HomeMapSelection?> _resolve(
    WidgetRef ref,
    MapController controller,
    MapEventClick event,
  ) async {
    if (await _findKmoniStation(controller, event.screenPoint) case (
      :final name,
      :final point,
    )) {
      return HomeMapKmoniStationSelection(name: name, point: point);
    }
    final eews = ref.read(eewAliveTelegramProvider) ?? const [];
    if (!_eewForecastResolver.hasForecast(eews)) {
      return null;
    }
    final region = await ref.read(
      jmaMapAreaForecastLocalEInsideProvider(
        lat_lng.LatLng(event.point.lat, event.point.lon),
      ).future,
    );
    final code = region?.property?.code;
    final name = region?.property?.name;
    if (code == null || name == null) {
      return null;
    }
    final latest = ref.read(eewAliveTelegramProvider) ?? const [];
    return _eewForecastResolver.resolve(eews: latest, regionCode: code) == null
        ? null
        : HomeMapEewRegionSelection(code: code, name: name, point: event.point);
  }

  Future<({String name, Geographic point})?> _findKmoniStation(
    MapController controller,
    Offset screenPoint,
  ) async {
    final hits = await controller.queryRenderedFeatures(
      .rect(Rect.fromCircle(center: screenPoint, radius: _kmoniHitRadius)),
      layerIds: const [
        KyoshinMonitorObservationLayer.layerId,
        KyoshinMonitorObservationLayer.iconLayerId,
      ],
    );
    final candidates = [
      for (final hit in hits)
        if ((hit.properties['name'], hit.geometry) case (
          final String name,
          Point(:final position),
        ))
          (
            name: name,
            point: Geographic(lon: position.x, lat: position.y),
            distance:
                (controller.toScreenLocation(
                          Geographic(lon: position.x, lat: position.y),
                        ) -
                        screenPoint)
                    .distance,
          ),
    ];
    return switch (minBy(candidates, (c) => c.distance)) {
      (:final name, :final point, distance: _) => (name: name, point: point),
      null => null,
    };
  }
}
