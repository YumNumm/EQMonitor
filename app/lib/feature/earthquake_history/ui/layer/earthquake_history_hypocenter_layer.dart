import 'dart:async';
import 'dart:convert';

import 'package:eqmonitor/core/component/badge/hypocenter_index_badge_map_image.dart';
import 'package:eqmonitor/core/component/badge/hypocenter_index_badge_slot_resolver.dart';
import 'package:eqmonitor/core/gen/assets.gen.dart';
import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/core/util/map/map_geo_json_source_updater.dart';
import 'package:eqmonitor/core/util/map/remove_map_style_resources.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_config_model.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_hypocenter_point.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_layer_parameter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';

/// 地震履歴詳細の震源マーカー
///
/// [points] の震源をすべて描き、番号を持つ震源にはマーカーの上へ番号バッジを添える。
/// [displayMode] に応じて不透明度を制御する。
/// [HypocenterDisplayMode.belowStations] の z 順制御は呼び出し側で行う。
class const EarthquakeHistoryHypocenterLayer({
  required final List<EarthquakeHistoryHypocenterPoint> points,
  final HypocenterDisplayMode displayMode = HypocenterDisplayMode.zoomFade,
  final EarthquakeHistoryMapLayerParameter parameter =
      const EarthquakeHistoryMapLayerParameter(),
  final String? belowLayerId,
  super.key,
}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styleController = MapController.maybeOf(context)?.style;
    final enqueue = useMapOperationQueue();
    final layerBuilder = useMemoized(
      EarthquakeHistoryHypocenterLayerBuilder.new,
    );
    final lifecycleToken = useRef<Object?>(null);
    final initialization = useRef<Future<void>?>(null);
    final isLayerInitialized = useRef(false);
    final registeredIndexes = useRef(<int>{});
    final geoJsonUpdater = useMemoized(MapGeoJsonSourceUpdater.new);
    final geoJson = const EarthquakeHistoryHypocenterGeoJsonBuilder().build(
      points: points,
    );
    final indexes = {
      for (final point in points)
        if (point.index case final index?) index,
    };

    useEffect(() {
      if (styleController == null) {
        return null;
      }

      final token = Object();
      lifecycleToken.value = token;
      isLayerInitialized.value = false;
      geoJsonUpdater.reset();
      initialization.value = enqueue(() async {
        if (lifecycleToken.value != token) {
          return;
        }
        await styleController.addImageFromAssets(
          id: EarthquakeHistoryHypocenterLayerBuilder.iconId,
          asset: Assets.images.map.normalHypocenter.path,
        );
        if (lifecycleToken.value != token) {
          return;
        }
        await styleController.sources.add(
          const GeoJsonSource.data(
            id: EarthquakeHistoryHypocenterLayerBuilder.sourceId,
            data: .text('{"type":"FeatureCollection","features":[]}'),
          ),
        );
      });

      return () {
        if (lifecycleToken.value == token) {
          lifecycleToken.value = null;
        }
        geoJsonUpdater.reset();
        unawaited(
          enqueue(() {
            final registered = registeredIndexes.value;
            registeredIndexes.value = {};
            return MapStyleResourceRemover.remove(
              styleController: styleController,
              layerIds: const [
                EarthquakeHistoryHypocenterLayerBuilder.indexLayerId,
                EarthquakeHistoryHypocenterLayerBuilder.layerId,
              ],
              sourceIds: const [
                EarthquakeHistoryHypocenterLayerBuilder.sourceId,
              ],
              imageIds: [
                EarthquakeHistoryHypocenterLayerBuilder.iconId,
                for (final index in registered)
                  EarthquakeHistoryHypocenterLayerBuilder.indexBadge.imageId(
                    index,
                  ),
              ],
            );
          }),
        );
      };
    }, [styleController]);

    useEffect(() {
      final token = lifecycleToken.value;
      final initialized = initialization.value;
      if (styleController == null || token == null || initialized == null) {
        return null;
      }
      unawaited(
        enqueue(() async {
          await initialized;
          if (lifecycleToken.value != token) {
            return;
          }
          if (isLayerInitialized.value) {
            await styleController.layers.remove(
              EarthquakeHistoryHypocenterLayerBuilder.indexLayerId,
            );
            await styleController.layers.remove(
              EarthquakeHistoryHypocenterLayerBuilder.layerId,
            );
          }
          if (lifecycleToken.value != token) {
            return;
          }
          await styleController.layers.add(
            layerBuilder.buildSymbolLayer(
              parameter: parameter,
              displayMode: displayMode,
            ),
            belowLayerId: belowLayerId,
          );
          // 番号は近接した震源のアイコンにも隠れないよう、アイコンの層より後に重ねる。
          await styleController.layers.add(
            layerBuilder.buildIndexLayer(
              parameter: parameter,
              displayMode: displayMode,
            ),
            belowLayerId: belowLayerId,
          );
          isLayerInitialized.value = true;
        }),
      );
      return null;
    }, [styleController, belowLayerId, parameter, displayMode]);

    useEffect(() {
      final token = lifecycleToken.value;
      if (styleController == null || token == null) {
        return null;
      }
      final initialized = initialization.value;
      unawaited(
        enqueue(() async {
          await initialized;
          for (final index in indexes.difference(registeredIndexes.value)) {
            if (lifecycleToken.value != token) {
              return;
            }
            await EarthquakeHistoryHypocenterLayerBuilder.indexBadge.add(
              styleController: styleController,
              index: index,
            );
            registeredIndexes.value = {...registeredIndexes.value, index};
          }
          await geoJsonUpdater.update(
            styleController: styleController,
            sourceId: EarthquakeHistoryHypocenterLayerBuilder.sourceId,
            geoJson: geoJson,
            initialization: initialized,
            isDisposed: () => lifecycleToken.value != token,
          );
        }),
      );
      return null;
      // indexes は geoJson と同じ points から作るため、geoJson の変化で必ず変わる。
      // ignore_keys: indexes
    }, [styleController, geoJson]);

    return const SizedBox.shrink();
  }
}

class const EarthquakeHistoryHypocenterGeoJsonBuilder() {
  String build({required List<EarthquakeHistoryHypocenterPoint> points}) {
    final slots = const HypocenterIndexBadgeSlotResolver().resolve([
      for (final point in points)
        if (point.index case final index?)
          (
            index: index,
            latitude: point.latitude,
            longitude: point.longitude,
          ),
    ]);
    return jsonEncode({
      'type': 'FeatureCollection',
      'features': <Map<String, dynamic>>[
        for (final point in points)
          {
            'type': 'Feature',
            'geometry': {
              'type': 'Point',
              'coordinates': [point.longitude, point.latitude],
            },
            'properties': <String, dynamic>{
              if (point.index case final index?) ...{
                EarthquakeHistoryHypocenterLayerBuilder.indexProperty: index,
                HypocenterIndexBadgeMapImage.slotProperty:
                    (slots[index] ?? HypocenterIndexBadgeSlot.top).name,
              },
            },
          },
      ],
    });
  }
}

class const EarthquakeHistoryHypocenterLayerBuilder() {
  static const sourceId = 'earthquake-history-hypocenter';
  static const layerId = 'earthquake-history-hypocenter-symbol';
  static const indexLayerId = 'earthquake-history-hypocenter-index';
  static const iconId = 'earthquake-history-hypocenter-icon';
  static const indexProperty = 'index';
  static const indexBadge = HypocenterIndexBadgeMapImage(
    idPrefix: 'earthquake-history-hypocenter-index-',
  );

  SymbolStyleLayer buildSymbolLayer({
    required EarthquakeHistoryMapLayerParameter parameter,
    required HypocenterDisplayMode displayMode,
  }) => SymbolStyleLayer(
    id: layerId,
    sourceId: sourceId,
    iconAllowOverlap: const .literal(true),
    iconIgnorePlacement: const .literal(true),
    iconImage: const .literal(iconId),
    iconSize: iconSize(parameter: parameter),
    iconOpacity: opacity(parameter: parameter, displayMode: displayMode),
  );

  SymbolStyleLayer buildIndexLayer({
    required EarthquakeHistoryMapLayerParameter parameter,
    required HypocenterDisplayMode displayMode,
  }) => SymbolStyleLayer(
    id: indexLayerId,
    sourceId: sourceId,
    filter: const .raw(['has', indexProperty]),
    iconAllowOverlap: const .literal(true),
    iconIgnorePlacement: const .literal(true),
    iconImage: indexBadge.iconImage,
    iconSize: iconSize(parameter: parameter),
    iconOffset: HypocenterIndexBadgeMapImage.iconOffset,
    iconOpacity: opacity(parameter: parameter, displayMode: displayMode),
  );

  Expression<num> iconSize({
    required EarthquakeHistoryMapLayerParameter parameter,
  }) => .raw([
    'interpolate',
    ['linear'],
    ['zoom'],
    3,
    parameter.hypocenterIconSizeMin,
    20,
    parameter.hypocenterIconSizeMax,
  ]);

  Expression<num> opacity({
    required EarthquakeHistoryMapLayerParameter parameter,
    required HypocenterDisplayMode displayMode,
  }) => switch (displayMode) {
    .zoomFade => .raw([
      'step',
      ['zoom'],
      1.0,
      parameter.hypocenterFadeZoom,
      parameter.hypocenterFadeOpacity,
    ]),
    .alwaysOpaque || .belowStations => const .literal(1.0),
  };
}
