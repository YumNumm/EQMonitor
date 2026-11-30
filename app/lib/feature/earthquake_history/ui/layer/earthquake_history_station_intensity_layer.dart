import 'dart:async';
import 'dart:convert';

import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/core/theme/model/intensity_colors.dart';
import 'package:eqmonitor/core/theme/provider/app_theme_notifier.dart';
import 'package:eqmonitor/core/util/converter/color_converter.dart';
import 'package:eqmonitor/core/util/map/map_geo_json_source_updater.dart';
import 'package:eqmonitor/core/util/map/remove_map_style_resources.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_config_model.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_layer_parameter.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/model/station_icon_image_expression.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/model/station_label_layer_builder.dart';
import 'package:eqmonitor/feature/map/features/icon/data/model/intensity_icon_data.dart';
import 'package:eqmonitor/feature/map/features/icon/data/provider/intensity_icon_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';

/// 地震履歴詳細の観測点震度レイヤー
///
/// stationDisplayMode に応じて観測点サイズを変更する。
/// showingLpgmIntensity が true の場合は長周期地震動階級で色分けする。
/// showStationLabel が true の場合は観測点名ラベルを表示する。
class const EarthquakeHistoryStationIntensityLayer({
  required final Earthquake earthquake,
  required final EarthquakeHistoryMapLayerParameter parameter,
  final StationDisplayMode stationDisplayMode = StationDisplayMode.auto,
  final bool showStationLabel = false,
  final bool showingLpgmIntensity = false,
  final String? belowLayerId,
  super.key,
}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final intensity = earthquake.intensity;

    final styleController = MapController.maybeOf(context)?.style;
    final colorModel = ref.watch(activeColorSetProvider).intensity;
    final iconData = ref.watch(intensityIconProvider).value;
    final iconPixelRatio = MediaQuery.devicePixelRatioOf(context);
    final enqueue = useMapOperationQueue();
    final layerBuilder = useMemoized(
      EarthquakeHistoryStationIntensityLayerBuilder.new,
    );
    final geoJsonBuilder = useMemoized(
      EarthquakeHistoryStationGeoJsonBuilder.new,
    );

    final lifecycleToken = useRef<Object?>(null);
    final initialization = useRef<Future<void>?>(null);
    final registeredIconData = useRef<IntensityIconData?>(null);
    final latestLayerConfiguration = useRef<Object?>(null);
    final layerGeneration = useRef(0);
    final activeLayerIds = useRef<List<String>>(const []);
    final geoJsonUpdater = useMemoized(MapGeoJsonSourceUpdater.new);
    final latestBelowLayerId = useRef(belowLayerId);
    latestBelowLayerId.value = belowLayerId;
    final latestParameter = useRef(parameter);
    latestParameter.value = parameter;
    final latestStationDisplayMode = useRef(stationDisplayMode);
    latestStationDisplayMode.value = stationDisplayMode;
    final latestShowStationLabel = useRef(showStationLabel);
    latestShowStationLabel.value = showStationLabel;
    final latestIconPixelRatio = useRef(iconPixelRatio);
    latestIconPixelRatio.value = iconPixelRatio;
    final latestIconData = useRef(iconData);
    latestIconData.value = iconData;
    // カメラ移動でも再buildされるため、観測データに変更がない間は再利用する。
    final geoJson = useMemoized(
      () => geoJsonBuilder.build(
        intensity: intensity,
        colorModel: colorModel,
        showingLpgmIntensity: showingLpgmIntensity,
      ),
      [intensity, colorModel, showingLpgmIntensity],
    );

    useEffect(() {
      if (styleController == null) {
        return null;
      }
      final token = Object();
      lifecycleToken.value = token;
      registeredIconData.value = null;
      latestLayerConfiguration.value = null;
      geoJsonUpdater.reset();
      initialization.value = enqueue(() async {
        if (lifecycleToken.value != token) {
          return;
        }
        await styleController.sources.add(
          const GeoJsonSource.data(
            id: EarthquakeHistoryStationIntensityLayerBuilder.sourceId,
            data: .text('{"type":"FeatureCollection","features":[]}'),
          ),
        );
        final cachedIconData = latestIconData.value;
        if (cachedIconData != null && lifecycleToken.value == token) {
          await styleController.addImages(cachedIconData.toMapStyleImages);
          registeredIconData.value = cachedIconData;
        }
        if (lifecycleToken.value != token) {
          return;
        }
        final layers = layerBuilder.buildStyleLayers(
          parameter: latestParameter.value,
          stationDisplayMode: latestStationDisplayMode.value,
          showStationLabel: latestShowStationLabel.value,
          hasIcon: latestIconData.value != null,
          iconPixelRatio: latestIconPixelRatio.value,
          generation: ++layerGeneration.value,
        );
        activeLayerIds.value = [for (final layer in layers) layer.id];
        for (final layer in layers) {
          await styleController.layers.add(
            layer,
            belowLayerId: latestBelowLayerId.value,
          );
        }
        latestLayerConfiguration.value = (
          belowLayerId: latestBelowLayerId.value,
          parameter: latestParameter.value,
          stationDisplayMode: latestStationDisplayMode.value,
          showStationLabel: latestShowStationLabel.value,
          hasIcon: latestIconData.value != null,
          iconPixelRatio: latestIconPixelRatio.value,
        );
      });

      return () {
        if (lifecycleToken.value == token) {
          lifecycleToken.value = null;
        }
        geoJsonUpdater.reset();
        unawaited(
          enqueue(() async {
            final layerIds = activeLayerIds.value;
            activeLayerIds.value = const [];
            await MapStyleResourceRemover.remove(
              styleController: styleController,
              layerIds: layerIds,
              sourceIds: const [
                EarthquakeHistoryStationIntensityLayerBuilder.sourceId,
              ],
            );
          }),
        );
      };
    }, [styleController]);

    useEffect(() {
      final token = lifecycleToken.value;
      final initialized = initialization.value;
      if (styleController == null ||
          token == null ||
          initialized == null ||
          iconData == null) {
        return null;
      }
      unawaited(
        enqueue(() async {
          await initialized;
          if (lifecycleToken.value != token ||
              identical(registeredIconData.value, iconData)) {
            return;
          }
          await styleController.addImages(iconData.toMapStyleImages);
          registeredIconData.value = iconData;
        }),
      );
      return null;
    }, [styleController, iconData]);

    useEffect(
      () {
        final token = lifecycleToken.value;
        final initialized = initialization.value;
        if (styleController == null || token == null || initialized == null) {
          return null;
        }
        final configuration = (
          belowLayerId: belowLayerId,
          parameter: parameter,
          stationDisplayMode: stationDisplayMode,
          showStationLabel: showStationLabel,
          hasIcon: iconData != null,
          iconPixelRatio: iconPixelRatio,
        );
        unawaited(
          enqueue(() async {
            await initialized;
            if (lifecycleToken.value != token ||
                latestLayerConfiguration.value == configuration) {
              return;
            }
            final previousLayerIds = activeLayerIds.value;
            activeLayerIds.value = const [];
            await MapStyleResourceRemover.remove(
              styleController: styleController,
              layerIds: previousLayerIds,
            );
            if (lifecycleToken.value != token) {
              return;
            }
            // MapLibre Native は同じ id の layer の minzoom だけが変わっても
            // タイルを再レイアウトしないため、作り直すたびに id を変える。
            final layers = layerBuilder.buildStyleLayers(
              parameter: parameter,
              stationDisplayMode: stationDisplayMode,
              showStationLabel: showStationLabel,
              hasIcon: iconData != null,
              iconPixelRatio: iconPixelRatio,
              generation: ++layerGeneration.value,
            );
            activeLayerIds.value = [for (final layer in layers) layer.id];
            for (final layer in layers) {
              await styleController.layers.add(
                layer,
                belowLayerId: belowLayerId,
              );
            }
            latestLayerConfiguration.value = configuration;
          }),
        );
        return null;
      },
      [
        styleController,
        belowLayerId,
        parameter,
        stationDisplayMode,
        showStationLabel,
        iconData,
        iconPixelRatio,
      ],
    );

    useEffect(() {
      final token = lifecycleToken.value;
      if (styleController == null || token == null) {
        return null;
      }
      unawaited(
        enqueue(
          () => geoJsonUpdater.update(
            styleController: styleController,
            sourceId: EarthquakeHistoryStationIntensityLayerBuilder.sourceId,
            geoJson: geoJson,
            initialization: initialization.value,
            isDisposed: () => lifecycleToken.value != token,
          ),
        ),
      );
      return null;
    }, [styleController, geoJson]);

    return const SizedBox.shrink();
  }
}

class const EarthquakeHistoryStationGeoJsonBuilder() {
  static const iconSmallPrefix = 'JmaIntensity.small.';
  static const iconSmallNoTextPrefix = 'JmaIntensity.smallWithoutText.';
  static const lpgmIconSmallPrefix = 'JmaLpgmIntensity.small.';
  static const lpgmIconSmallNoTextPrefix = 'JmaLpgmIntensity.smallWithoutText.';

  String build({
    required EarthquakeIntensity? intensity,
    required IntensityColors colorModel,
    required bool showingLpgmIntensity,
  }) => showingLpgmIntensity
      ? buildLpgmGeoJson(intensity: intensity, colorModel: colorModel)
      : buildJmaGeoJson(intensity: intensity, colorModel: colorModel);

  String buildJmaGeoJson({
    required EarthquakeIntensity? intensity,
    required IntensityColors colorModel,
  }) {
    if (intensity == null) {
      return jsonEncode({'type': 'FeatureCollection', 'features': <dynamic>[]});
    }

    final features = <Map<String, dynamic>>[];
    for (final entry in intensity.intensityTree.entries) {
      for (final region in entry.value) {
        for (final city in region.cities) {
          for (final stationNode in city.stations) {
            final jmaIntensity = stationNode.intensity?.maxIntensity;
            if (jmaIntensity == null) {
              continue;
            }
            final color = colorModel
                .fromJmaIntensity(jmaIntensity)
                .background
                .toHexStringRGB();
            final isMax = intensity.maxIntensity == jmaIntensity;
            final station = stationNode.station;
            features.add({
              'type': 'Feature',
              'geometry': {
                'type': 'Point',
                'coordinates': [station.location.lon, station.location.lat],
              },
              'properties': {
                'color': color,
                'name': station.name.ja,
                'isMax': isMax,
                'iconIdFull': '$iconSmallPrefix${jmaIntensity.name}',
                'iconIdPlain': '$iconSmallNoTextPrefix${jmaIntensity.name}',
                'sortKey': jmaIntensity.index,
              },
            });
          }
        }
      }
    }

    return jsonEncode({'type': 'FeatureCollection', 'features': features});
  }

  String buildLpgmGeoJson({
    required EarthquakeIntensity? intensity,
    required IntensityColors colorModel,
  }) {
    if (intensity == null) {
      return jsonEncode({'type': 'FeatureCollection', 'features': <dynamic>[]});
    }

    final features = <Map<String, dynamic>>[];
    for (final entry in intensity.lpgmIntensityTree.entries) {
      for (final region in entry.value) {
        for (final city in region.cities) {
          for (final stationNode in city.stations) {
            final lpgmIntensity = stationNode.intensity?.maxLpgmIntensity;
            if (lpgmIntensity == null) {
              continue;
            }
            final color = colorModel
                .fromJmaLpgmIntensity(lpgmIntensity)
                .background
                .toHexStringRGB();
            final isMax = intensity.maxLpgmIntensity == lpgmIntensity;
            final station = stationNode.station;
            features.add({
              'type': 'Feature',
              'geometry': {
                'type': 'Point',
                'coordinates': [station.location.lon, station.location.lat],
              },
              'properties': {
                'color': color,
                'name': station.name.ja,
                'isMax': isMax,
                'iconIdFull': '$lpgmIconSmallPrefix${lpgmIntensity.name}',
                'iconIdPlain':
                    '$lpgmIconSmallNoTextPrefix${lpgmIntensity.name}',
                'sortKey': lpgmIntensity.index,
              },
            });
          }
        }
      }
    }

    return jsonEncode({'type': 'FeatureCollection', 'features': features});
  }
}

class const EarthquakeHistoryStationIntensityLayerBuilder() {
  static const sourceId = 'eq-history-station-intensity';
  static const iconLayerId = 'eq-history-station-intensity-icon';
  static const labelLayerId = 'eq-history-station-intensity-label';

  static String iconLayerIdOf(int generation) => '$iconLayerId-$generation';

  static String labelLayerIdOf(int generation) => '$labelLayerId-$generation';

  static bool isIconLayerId(String? id) =>
      id != null && id.startsWith('$iconLayerId-');

  List<StyleLayer> buildStyleLayers({
    required EarthquakeHistoryMapLayerParameter parameter,
    required StationDisplayMode stationDisplayMode,
    required bool showStationLabel,
    required bool hasIcon,
    required double iconPixelRatio,
    required int generation,
  }) => [
    if (showStationLabel)
      buildLabelLayer(
        id: labelLayerIdOf(generation),
        parameter: parameter,
        iconPixelRatio: iconPixelRatio,
      ),
    if (hasIcon)
      buildIconLayer(
        id: iconLayerIdOf(generation),
        parameter: parameter,
        stationDisplayMode: stationDisplayMode,
        showStationLabel: showStationLabel,
      ),
  ];

  SymbolStyleLayer buildIconLayer({
    required String id,
    required EarthquakeHistoryMapLayerParameter parameter,
    required StationDisplayMode stationDisplayMode,
    required bool showStationLabel,
  }) {
    return SymbolStyleLayer(
      id: id,
      sourceId: sourceId,
      minZoom: parameter.stationMinZoom,
      iconImage: .raw(
        const StationIconImageExpressionBuilder().build(
          stationDisplayMode: stationDisplayMode,
          stationTextZoom: parameter.stationTextZoom,
        ),
      ),
      iconAllowOverlap: const .literal(true),
      iconIgnorePlacement: .literal(!showStationLabel),
      sortKey: const .raw(['get', 'sortKey']),
      iconSize: .raw([
        'interpolate',
        ['linear'],
        ['zoom'],
        3,
        parameter.stationIconSizeMin,
        7,
        parameter.stationIconSizeMid,
        20,
        parameter.stationIconSizeMax,
      ]),
    );
  }

  SymbolStyleLayer buildLabelLayer({
    required String id,
    required EarthquakeHistoryMapLayerParameter parameter,
    required double iconPixelRatio,
  }) => const StationLabelLayerBuilder().build(
    id: id,
    sourceId: sourceId,
    parameter: parameter,
    iconPixelRatio: iconPixelRatio,
  );
}
