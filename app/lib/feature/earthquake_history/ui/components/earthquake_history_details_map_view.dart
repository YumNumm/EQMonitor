import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'package:eqmonitor/core/component/error/error_card.dart';
import 'package:eqmonitor/core/component/progress/accessible_progress_indicator.dart';
import 'package:eqmonitor/core/component/sheet/app_sheet_route.dart';
import 'package:eqmonitor/core/model/intensity/jma_lpgm_intensity.dart';
import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/provider/map/jma_map_provider.dart';
import 'package:eqmonitor/core/provider/map/jma_map_utility.dart';
import 'package:eqmonitor/core/router/router.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/earthquake_history_hypocenter_points_resolver.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/earthquake_history_map_bounds_calculator.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_config_model.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_layer_parameter.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_selection.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_intensity_area_filter.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/intensity_display_mode.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/lpgm_intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_class.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_config_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_map_focus_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_map_layer_parameter_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/provider/shindo_db_intensity_tree_provider.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/action/earthquake_history_map_fit_bounds_action.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_history_map_camera.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_history_map_popup.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/modal/earthquake_history_debug_sheet.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/modal/earthquake_history_details_settings_sheet.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/region_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_intensity_content.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_station_detail_sheet.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_history_selection_tooltip.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_area_icon_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_details_estimated_intensity_dem_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_details_estimated_intensity_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_fill_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_hypocenter_error_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_hypocenter_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_selected_area_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_shindo_db_station_layer.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/layer/earthquake_history_station_intensity_layer.dart';
import 'package:eqmonitor/feature/home/data/model/home_configuration_model.dart';
import 'package:eqmonitor/feature/home/data/notifier/home_configuration_notifier.dart';
import 'package:eqmonitor/feature/home/ui/component/map/home_map_options.dart';
import 'package:eqmonitor/feature/intensity_history/data/model/region_code_mapping.dart';
import 'package:eqmonitor/feature/map/data/model/map_configuration.dart';
import 'package:eqmonitor/feature/map/data/notifier/map_configuration_notifier.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:eqmonitor/feature/map/ui/map_operation_queue_scope.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:eqmonitor/feature/settings/features/debug/debug_provider.dart';
import 'package:eqmonitor/feature/map/data/model/map_camera_bounds.dart';
import 'package:eqmonitor/feature/map/data/model/map_camera_bounds_fit_result.dart';
import 'package:eqmonitor/feature/map/data/provider/map_focus_bounds_debug_provider.dart';
import 'package:eqmonitor/feature/map/ui/map_focus_bounds_debug_layer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:jma_map/jma_map.dart';
import 'package:m3e_core/m3e_core.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistoryDetailsMapView({
  required final Earthquake earthquake,
  required final IntensityDisplayMode displayMode,
  required final bool showingDb,
  super.key,
}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mapConfiguration = ref.watch(mapConfigurationProvider);
    final requiresRegionMap =
        !showingDb &&
        ref
            .watch(earthquakeHistoryMapBoundsCalculatorProvider)
            .requiresRegionMap(earthquake: earthquake, dbTree: null);
    final regionMap = requiresRegionMap ? ref.watch(jmaMapProvider) : null;
    if (requiresRegionMap && regionMap?.value == null) {
      return switch (regionMap) {
        AsyncError(:final error) => Center(child: ErrorCard(error: error)),
        _ => const Center(child: AccessibleCircularProgressIndicator()),
      };
    }

    return switch (mapConfiguration) {
      AsyncData(value: MapConfiguration(styleString: final styleString?)) =>
        MapOperationQueueScope(
          child: LayoutBuilder(
            builder: (context, constraints) => _MapContent(
              styleString: styleString,
              earthquake: earthquake,
              displayMode: displayMode,
              showingDb: showingDb,
              regionMap: regionMap?.value?.areaForecastLocalE,
              viewportSize: constraints.biggest,
            ),
          ),
        ),
      AsyncError(:final error) => Center(child: ErrorCard(error: error)),
      _ => const Center(child: AccessibleCircularProgressIndicator()),
    };
  }
}

/// 地震履歴地図画面でデバッグ操作を表示するか判定する。
class const EarthquakeHistoryDebuggerVisibility() {
  bool shouldShow({
    required bool isDebugBuild,
    required AsyncValue<bool> debugPreference,
  }) => debugPreference.value ?? isDebugBuild;
}

class const _MapContent({
  required final String styleString,
  required final JmaMap_JmaMapData? regionMap,
  required final Size viewportSize,
  required final Earthquake earthquake,
  required final IntensityDisplayMode displayMode,
  required final bool showingDb,
}) extends HookConsumerWidget {
  static const _dbStationLayerId = 'eq-history-shindo-db-station-icon';
  static const _regionSourceLayerId = 'areaForecastLocalE';
  static const _citySourceLayerId = 'areaInformationCityQuake';
  static const _regionLabelSourceLayerId =
      EarthquakeHistoryAreaIconLayerBuilder.regionSourceLayerId;
  static const _cityLabelSourceLayerId =
      EarthquakeHistoryAreaIconLayerBuilder.citySourceLayerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final details =
        ref.watch(earthquakeHistoryConfigProvider).value?.details ??
        const EarthquakeHistoryDetailsConfig();
    final stationAnchor = details.hypocenterAboveStations
        ? BaseLayer.markerLowerAnchor.name
        : BaseLayer.markerUpperAnchor.name;
    final hypocenterAnchor = details.hypocenterAboveStations
        ? BaseLayer.markerUpperAnchor.name
        : BaseLayer.markerLowerAnchor.name;
    final parameter = ref.watch(
      earthquakeHistoryMapLayerParameterProvider.select(
        (v) => v.value ?? const EarthquakeHistoryMapLayerParameter(),
      ),
    );
    final mapSettings = ref.watch(
      homeConfigurationProvider.select(
        (v) => v.value?.map ?? const HomeMapSettings(),
      ),
    );
    final isDebugger = const EarthquakeHistoryDebuggerVisibility().shouldShow(
      isDebugBuild: kDebugMode,
      debugPreference: ref.watch(debugProvider),
    );
    final mapController = useState<MapController?>(null);
    final isFocusBoundsDebugEnabled = ref.watch(
      isMapFocusBoundsDebugEnabledProvider,
    );
    final fittedBounds = useState<MapCameraBounds?>(null);

    ref.listen(earthquakeHistoryMapFocusProvider(earthquake.eventId), (
      _,
      next,
    ) async {
      if (next == null) {
        return;
      }
      if (!context.mounted) {
        return;
      }
      final controller = mapController.value;
      if (controller == null) {
        return;
      }
      final geo = const EarthquakeHistoryMapCamera().focusGeographic(
        earthquake,
        next,
      );
      if (geo == null) {
        return;
      }
      await controller.animateCamera(
        CameraUpdate.position(
          center: geo,
          zoom: kEarthquakeHistoryMapFocusZoom,
        ),
        animation: const CameraAnimation.fly(duration: Duration(seconds: 2)),
      );
      ref
          .read(earthquakeHistoryMapFocusProvider(earthquake.eventId).notifier)
          .select(null);
    });

    // AsyncLoading中も前回値を保持し、provider再読込のたびにレイヤーが
    // 消えて再構築される（ちらつく）のを防ぐ。
    // (Riverpod 3系では AsyncValue.value がロード中も前回値を返す)
    final ShindoDbIntensityTree? dbTree = showingDb
        ? ref.watch(shindoDbIntensityTreeProvider(earthquake.eventId)).value
        : null;

    final tileUrl = earthquake.estimatedIntensityTileUrl;
    final demTileUrl = earthquake.estimatedIntensityDemTileUrl;
    final showingLpgmIntensity = displayMode == IntensityDisplayMode.lpgm;
    final showEstimated = displayMode == IntensityDisplayMode.estimated;
    final showStations = showEstimated
        ? details.showStationsOnEstimatedIntensity
        : details.showStations;
    final selectionScope = (displayMode, showingDb, dbTree, showStations);
    final selectionState =
        useState<({Object scope, EarthquakeHistoryMapSelection selection})?>(
          null,
        );
    final selected = switch (selectionState.value) {
      (:final scope, :final selection) when scope == selectionScope =>
        selection,
      _ => null,
    };
    void select(EarthquakeHistoryMapSelection? selection) {
      selectionState.value = switch (selection) {
        final value? => (scope: selectionScope, selection: value),
        null => null,
      };
    }

    // マーカー・初期カメラ・全体表示が同じ震源を指すよう、ここで一度だけ決める。
    final hypocenterPoints = const EarthquakeHistoryHypocenterPointsResolver()
        .resolve(earthquake: earthquake, showingDb: showingDb);

    const mapCamera = EarthquakeHistoryMapCamera();
    var center = mapCamera.initialCenter(hypocenterPoints);
    var zoom = mapCamera.initialZoom(hypocenterPoints);
    final (:maxZoom, :movements) = const HomeMapOptionsBuilder().sharedOptions(
      mapSettings,
    );
    final initialBounds = switch (regionMap) {
      final map? => mapCamera.initialRegionBounds(
        earthquake: earthquake,
        regionMap: map,
      ),
      null => null,
    };
    if (regionMap != null) {
      final fit = mapCamera.initialRegionCamera(
        bounds: initialBounds,
        viewportSize: viewportSize,
        maxZoom: maxZoom,
      );
      if (fit case MapCameraBoundsFitSucceeded(:final camera)) {
        center = Geographic(
          lon: camera.centerLongitude,
          lat: camera.centerLatitude,
        );
        zoom = camera.zoom;
      }
      // 観測区域から表示範囲を求められない場合は、震源 → 既定位置の順で
      // 算出済みの initialCenter / initialZoom のまま地図を表示する。
    }
    final mapOptions = MapOptions(
      style: MapStyle.file(styleString),
      initCamera: CameraUpdate.position(center: center, zoom: zoom),
      maxZoom: maxZoom,
      movements: movements,
    );
    final hypocenterLayer = EarthquakeHistoryHypocenterLayer(
      key: const ValueKey('hypocenter'),
      belowLayerId: hypocenterAnchor,
      points: hypocenterPoints,
      parameter: parameter,
    );

    return Stack(
      children: [
        MapLibreMap(
          options: mapOptions,
          onMapCreated: (controller) {
            mapController.value = controller;
          },
          onCameraMoveStart: (_) => select(null),
          onClick: (event) async {
            final controller = mapController.value;
            if (controller == null) {
              return;
            }
            final jmaMap = await ref.read(jmaMapProvider.future);

            if (context.mounted) {
              await _handleTap(
                mapController: controller,
                ref: ref,
                event: event,
                jmaMap: jmaMap,
                dbTree: dbTree,
                showingDb: showingDb,
                showingLpgmIntensity: showingLpgmIntensity,
                selected: selected,
                onSelected: select,
              );
            }
          },
          children: [
            if (showEstimated && demTileUrl != null)
              EarthquakeHistoryDetailsEstimatedIntensityDemLayer(
                key: const ValueKey('estimated-dem'),
                tileUrl: demTileUrl,
                displayMode: details.estimatedIntensityDemDisplayMode,
                palette: details.estimatedIntensityDemPalette,
              )
            else if (showEstimated && tileUrl != null)
              EarthquakeHistoryDetailsEstimatedIntensityLayer(
                key: const ValueKey('estimated'),
                tileUrl: tileUrl,
              ),
            if (showingDb) ...[
              if (dbTree != null &&
                  (!showEstimated || details.showStationsOnEstimatedIntensity))
                EarthquakeHistoryShindoDbStationLayer(
                  key: const ValueKey('shindo-db-station'),
                  belowLayerId: stationAnchor,
                  tree: dbTree,
                  parameter: parameter,
                  showStationLabel: true,
                ),
            ] else ...[
              if (!showEstimated) ...[
                EarthquakeHistoryFillLayer(
                  key: const ValueKey('fill'),
                  earthquake: earthquake,
                  parameter: parameter,
                  showingLpgmIntensity: showingLpgmIntensity,
                ),
                if (details.showAreaIcons)
                  EarthquakeHistoryAreaIconLayer(
                    key: const ValueKey('area-icon'),
                    earthquake: earthquake,
                    parameter: parameter,
                    stationMinZoom: showStations
                        ? parameter.stationMinZoom
                        : null,
                    showingLpgmIntensity: showingLpgmIntensity,
                  ),
                EarthquakeHistoryHypocenterErrorLayer(
                  key: const ValueKey('hypocenter-error'),
                  belowLayerId: BaseLayer.markerBackgroundAnchor.name,
                  earthquake: earthquake,
                  parameter: parameter,
                ),
              ],
              if (showStations)
                EarthquakeHistoryStationIntensityLayer(
                  key: const ValueKey('station'),
                  belowLayerId: stationAnchor,
                  earthquake: earthquake,
                  parameter: parameter,
                  showingLpgmIntensity: showingLpgmIntensity,
                  showStationLabel: true,
                ),
            ],
            EarthquakeHistorySelectedAreaLayer(
              key: const ValueKey('selected-area'),
              selection: switch (selected) {
                final EarthquakeHistoryAreaSelection area => area,
                _ => null,
              },
            ),
            hypocenterLayer,
            if (isFocusBoundsDebugEnabled)
              MapFocusBoundsDebugLayer(
                key: const ValueKey('focus-bounds-debug'),
                bounds: fittedBounds.value ?? initialBounds,
              ),
            if (selected case final selection?)
              EarthquakeHistorySelectionTooltip(
                key: const ValueKey('selection-tooltip'),
                selection: selection,
                onTap: switch (selection) {
                  EarthquakeHistoryShindoDbStationSelection(:final station) =>
                    () => showM3EModalBottomSheet<void>(
                      isScrollControlled: false,
                      useSafeArea: false,
                      style: const M3EBottomSheetStyle(
                        padding: EdgeInsets.zero,
                      ),
                      context: context,
                      clipBehavior: Clip.antiAlias,
                      builder: (_) =>
                          ShindoDbStationDetailSheet(station: station),
                    ),
                  EarthquakeHistoryJmaStationSelection() => null,
                  final EarthquakeHistoryAreaSelection area =>
                    () => _showAreaDetail(
                      context: context,
                      ref: ref,
                      area: area,
                      dbTree: dbTree,
                    ),
                },
              ),
          ],
        ),

        // コントローラカード（右上）
        Positioned(
          top: 8,
          right: 8,
          child: SafeArea(
            child: _MapControllerCard(
              showingDb: showingDb,
              onFitBoundsTap: () async {
                final controller = mapController.value;
                if (controller == null) {
                  return;
                }
                final bounds = await ref
                    .read(earthquakeHistoryMapFitBoundsActionProvider)
                    .handle(
                      ref: ref,
                      controller: controller,
                      earthquake: earthquake,
                      hypocenterPoints: hypocenterPoints,
                      dbTree: dbTree,
                    );
                if (bounds != null && context.mounted) {
                  fittedBounds.value = bounds;
                }
              },
              onDebugTap: isDebugger
                  ? () async {
                      await ref
                          .read(earthquakeHistoryDebugSheetActionProvider)
                          .show(context: context, eventId: earthquake.eventId);
                    }
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _handleTap({
    required MapController mapController,
    required WidgetRef ref,
    required MapEventClick event,
    required Map<JmaMapType, JmaMap_JmaMapData> jmaMap,
    required bool showingDb,
    required bool showingLpgmIntensity,
    required EarthquakeHistoryMapSelection? selected,
    required void Function(EarthquakeHistoryMapSelection?) onSelected,
    ShindoDbIntensityTree? dbTree,
  }) async {
    final hits = await mapController.queryRenderedFeatures(
      .point(event.screenPoint),
    );
    final next = _resolveSelection(
      ref: ref,
      event: event,
      hits: hits,
      jmaMap: jmaMap,
      showingDb: showingDb,
      showingLpgmIntensity: showingLpgmIntensity,
      dbTree: dbTree,
    );
    onSelected(
      next != null && !_isSameTarget(next, selected) ? next : null,
    );
  }

  EarthquakeHistoryMapSelection? _resolveSelection({
    required WidgetRef ref,
    required MapEventClick event,
    required List<RenderedFeature> hits,
    required Map<JmaMapType, JmaMap_JmaMapData> jmaMap,
    required bool showingDb,
    required bool showingLpgmIntensity,
    ShindoDbIntensityTree? dbTree,
  }) {
    if (dbTree != null && hits.any((h) => h.layerId == _dbStationLayerId)) {
      final result = _findNearestDbStation(event.point, dbTree);
      if (result == null) {
        return null;
      }
      final (station, _) = result;
      return switch (station.location) {
        final location? => EarthquakeHistoryShindoDbStationSelection(
          station: station,
          point: Geographic(lon: location.lon, lat: location.lat),
        ),
        null => null,
      };
    }

    if (hits.any(
      (h) =>
          h.layerId ==
          EarthquakeHistoryStationIntensityLayerBuilder.iconLayerId,
    )) {
      final stationNode = _findNearestStation(
        event.point,
        showingLpgmIntensity: showingLpgmIntensity,
      );
      if (stationNode == null) {
        return null;
      }
      return EarthquakeHistoryJmaStationSelection(
        station: stationNode,
        showingLpgmIntensity: showingLpgmIntensity,
      );
    }

    // 震度DBの読み込み中は地図に震度を描画していないため、XML の震度を出さない
    if (showingDb && dbTree == null) {
      return null;
    }

    final iconHit = hits.firstWhereOrNull(
      (h) =>
          h.layerId?.startsWith('eq-history-') == true &&
          (h.sourceLayer == _regionLabelSourceLayerId ||
              h.sourceLayer == _cityLabelSourceLayerId),
    );
    if (iconHit != null) {
      final isCity = iconHit.sourceLayer == _cityLabelSourceLayerId;
      final code = iconHit.properties[isCity ? 'regioncode' : 'code'];
      if (code is String) {
        return _areaSelection(
          ref: ref,
          code: code,
          isCity: isCity,
          point: switch (iconHit.geometry) {
            Point(:final position) => Geographic(
              lon: position.x,
              lat: position.y,
            ),
            _ => event.point,
          },
          jmaMap: jmaMap,
          showingLpgmIntensity: showingLpgmIntensity,
          dbTree: dbTree,
        );
      }
    }

    final isCity = hits.any((h) => h.sourceLayer == _citySourceLayerId);
    final isRegion = hits.any((h) => h.sourceLayer == _regionSourceLayerId);
    if (!isCity && !isRegion) {
      return null;
    }

    final mapData = isCity
        ? jmaMap.areaInformationCity
        : jmaMap.areaForecastLocalE;
    final latLng = JmaMap_LatLng(lat: event.point.lat, lng: event.point.lon);
    final item = JmaMapUtility().findNearestItem(latLng, mapData).item;
    if (item == null) {
      return null;
    }
    return _areaSelection(
      ref: ref,
      code: item.property.code,
      isCity: isCity,
      point: event.point,
      jmaMap: jmaMap,
      showingLpgmIntensity: showingLpgmIntensity,
      dbTree: dbTree,
      name: item.property.name,
    );
  }

  EarthquakeHistoryAreaSelection _areaSelection({
    required WidgetRef ref,
    required String code,
    required bool isCity,
    required Geographic point,
    required Map<JmaMapType, JmaMap_JmaMapData> jmaMap,
    required bool showingLpgmIntensity,
    ShindoDbIntensityTree? dbTree,
    String? name,
  }) {
    final mapData = isCity
        ? jmaMap.areaInformationCity
        : jmaMap.areaForecastLocalE;
    final resolvedName =
        name ??
        mapData.data
            .firstWhereOrNull((item) => item.property.code == code)
            ?.property
            .name ??
        code;
    return switch (dbTree) {
      final tree? => EarthquakeHistoryAreaSelection(
        code: code,
        name: resolvedName,
        isCity: isCity,
        point: point,
        maxShindoDbClass: maxBy(
          ref
              .read(earthquakeIntensityAreaFilterProvider)
              .filterDatabase(tree: tree, code: code, isCity: isCity)
              .tree
              .entries
              .where((entry) => entry.value.isNotEmpty)
              .map((entry) => entry.key),
          (cls) => cls.orderIndex,
        ),
      ),
      null when showingLpgmIntensity => EarthquakeHistoryAreaSelection(
        code: code,
        name: resolvedName,
        isCity: isCity,
        point: point,
        maxLpgmIntensity: _findMaxLpgmIntensity(code, isCity: isCity),
      ),
      null => EarthquakeHistoryAreaSelection(
        code: code,
        name: resolvedName,
        isCity: isCity,
        point: point,
        maxIntensity: isCity
            ? _findCityByCode(code)?.maxIntensity
            : _findRegionByCode(code)?.maxIntensity,
      ),
    };
  }

  JmaLpgmIntensity? _findMaxLpgmIntensity(
    String code, {
    required bool isCity,
  }) {
    final nodes =
        earthquake.intensity?.lpgmIntensityTree.values.flattened ??
        const <PrefectureLpgmIntensityNode>[];
    final levels = isCity
        ? nodes
              .expand((region) => region.cities)
              .where((city) => city.city.code == code)
              .map((city) => city.maxLpgmIntensity)
        : nodes
              .where((region) => region.region.code == code)
              .map((region) => region.maxLpgmIntensity);
    return maxBy(levels.nonNulls, (level) => level.orderIndex);
  }

  bool _isSameTarget(
    EarthquakeHistoryMapSelection next,
    EarthquakeHistoryMapSelection? current,
  ) => switch ((next, current)) {
    (
      EarthquakeHistoryShindoDbStationSelection(station: final a),
      EarthquakeHistoryShindoDbStationSelection(station: final b),
    ) =>
      a == b,
    (
      EarthquakeHistoryJmaStationSelection(station: final a),
      EarthquakeHistoryJmaStationSelection(station: final b),
    ) =>
      a.station.code == b.station.code,
    (
      EarthquakeHistoryAreaSelection(code: final a, isCity: final aIsCity),
      EarthquakeHistoryAreaSelection(code: final b, isCity: final bIsCity),
    ) =>
      a == b && aIsCity == bIsCity,
    _ => false,
  };

  Future<void> _showAreaDetail({
    required BuildContext context,
    required WidgetRef ref,
    required EarthquakeHistoryAreaSelection area,
    ShindoDbIntensityTree? dbTree,
  }) async {
    final EarthquakeHistoryAreaSelection(:code, :name, :isCity) = area;

    // 都道府県コードを解決してディープリンクルートを構築する
    final prefectures =
        ref
            .read(parameterSetProvider)
            .whenOrNull(data: (p) => p.earthquake.prefectures) ??
        [];

    final filter = ref.read(earthquakeIntensityAreaFilterProvider);
    final filteredEarthquake = filter.filterEarthquake(
      earthquake: earthquake,
      code: code,
      isCity: isCity,
    );
    final hasJmaObservation = switch (filteredEarthquake.intensity) {
      final intensity? =>
        intensity.intensityTree.isNotEmpty || intensity.regions.isNotEmpty,
      null => false,
    };
    // null のときはポップアップ側で「観測なし」を表示する
    final Widget? intensityContent = switch (dbTree) {
      final tree? => ShindoDbIntensityContent(
        tree: filter.filterDatabase(tree: tree, code: code, isCity: isCity),
      ),
      null when hasJmaObservation => JmaIntensityContent(
        item: filteredEarthquake,
        isPreliminary: earthquake.intensity?.intensityTree.isEmpty ?? true,
      ),
      null => null,
    };

    if (isCity) {
      final cityNode = _findCityByCode(code);
      final prefCode = RegionCodeMapping.prefectureCodeOfCity(
        code,
        prefectures,
      );
      final intensityHistoryRoute = prefCode != null
          ? IntensityHistoryRoute(prefectureCode: prefCode, cityCode: code)
          : null;
      await ref
          .read(earthquakeHistoryMapPopupActionProvider)
          .showArea(
            context,
            areaName: name,
            intensityContent: intensityContent,
            maxIntensity: dbTree == null ? cityNode?.maxIntensity : null,
            intensityHistoryRoute: intensityHistoryRoute,
          );
    } else {
      final region = _findRegionByCode(code);
      await ref
          .read(earthquakeHistoryMapPopupActionProvider)
          .showArea(
            context,
            areaName: name,
            intensityContent: intensityContent,
            maxIntensity: dbTree == null ? region?.maxIntensity : null,
          );
    }
  }

  StationLpgmIntensityNode? _findNearestStation(
    Geographic point, {
    required bool showingLpgmIntensity,
  }) {
    final intensity = earthquake.intensity;
    if (intensity == null) {
      return null;
    }

    // 地図のアイコンと同じツリーから探索する (LPGM 表示中は長周期のツリー)
    final candidates = showingLpgmIntensity
        ? intensity.lpgmIntensityTree.values
              .expand((prefectures) => prefectures)
              .expand((prefecture) => prefecture.cities)
              .expand((city) => city.stations)
              .where((node) => node.intensity?.maxLpgmIntensity != null)
        : intensity.intensityTree.values
              .expand((prefectures) => prefectures)
              .expand((prefecture) => prefecture.cities)
              .expand((city) => city.stations)
              .map(
                (node) => StationLpgmIntensityNode(
                  station: node.station,
                  intensity: node.intensity,
                ),
              );

    StationLpgmIntensityNode? nearest;
    var minDist = double.infinity;
    for (final stationNode in candidates) {
      final station = stationNode.station;
      final dist =
          math.pow(station.location.lat - point.lat, 2) +
          math.pow(station.location.lon - point.lon, 2);
      if (dist < minDist) {
        minDist = dist.toDouble();
        nearest = stationNode;
      }
    }

    return nearest;
  }

  (ShindoDbStationNode, ShindoDbIntensityClass)? _findNearestDbStation(
    Geographic point,
    ShindoDbIntensityTree tree,
  ) {
    ShindoDbStationNode? nearest;
    ShindoDbIntensityClass? nearestClass;
    var minDist = double.infinity;

    void check(ShindoDbStationNode station, ShindoDbIntensityClass cls) {
      final loc = station.location;
      if (loc == null) {
        return;
      }
      final dist =
          math.pow(loc.lat - point.lat, 2) + math.pow(loc.lon - point.lon, 2);
      if (dist < minDist) {
        minDist = dist.toDouble();
        nearest = station;
        nearestClass = cls;
      }
    }

    for (final entry in tree.tree.entries) {
      final cls = entry.key;
      for (final pref in entry.value) {
        for (final cityNode in pref.cities) {
          for (final station in cityNode.stations) {
            check(station, cls);
          }
        }
      }
    }
    for (final entry in tree.unresolvedStations.entries) {
      final cls = entry.key;
      for (final station in entry.value) {
        check(station, cls);
      }
    }

    final resolvedNearest = nearest;
    final resolvedNearestClass = nearestClass;
    if (resolvedNearest == null || resolvedNearestClass == null) {
      return null;
    }
    return (resolvedNearest, resolvedNearestClass);
  }

  CityIntensityNode? _findCityByCode(String code) {
    final intensity = earthquake.intensity;
    if (intensity == null) {
      return null;
    }
    for (final entry in intensity.intensityTree.entries) {
      for (final region in entry.value) {
        for (final city in region.cities) {
          if (city.city.code == code) {
            return city;
          }
        }
      }
    }
    return null;
  }

  IntensityRegion? _findRegionByCode(String code) {
    final intensity = earthquake.intensity;
    if (intensity == null) {
      return null;
    }
    for (final regions in intensity.regions.values) {
      for (final region in regions) {
        if (region.region.code == code) {
          return region;
        }
      }
    }
    return null;
  }
}

class const _MapControllerCard({
  required final bool showingDb,
  required final Future<void> Function() onFitBoundsTap,
  required final Future<void> Function()? onDebugTap,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colorTheme = context.designSystem.colorTheme;
    const divider = Padding(
      padding: EdgeInsets.symmetric(horizontal: 4),
      child: Divider(height: 0),
    );

    return Card(
      color: colorTheme.surfaceContainerHighest,
      clipBehavior: .hardEdge,
      elevation: 0,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(12)),
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: .min,
          children: [
            IconButton(
              tooltip: '地震履歴詳細の設定',
              icon: const Icon(Icons.settings_outlined),
              onPressed: () async {
                await Navigator.of(context).push<void>(
                  AppSheetRoute(
                    builder: (_) => EarthquakeHistoryDetailsSettingsSheet(
                      showingDb: showingDb,
                    ),
                  ),
                );
              },
            ),
            divider,
            InkWell(
              onTap: () async {
                await HapticFeedback.lightImpact();
                await onFitBoundsTap();
              },
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.zoom_out_map_rounded),
              ),
            ),
            if (onDebugTap != null) ...[
              divider,
              InkWell(
                onTap: () async {
                  await HapticFeedback.lightImpact();
                  await onDebugTap?.call();
                },
                child: const Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.bug_report_rounded),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
