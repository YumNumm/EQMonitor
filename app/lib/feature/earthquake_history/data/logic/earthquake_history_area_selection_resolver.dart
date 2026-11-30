import 'package:collection/collection.dart';
import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/core/model/intensity/jma_lpgm_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_hypocenter_point.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_selection.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_intensity_area_filter.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/lpgm_intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_class.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_tree.dart';
import 'package:jma_map/jma_map.dart';
import 'package:maplibre/maplibre.dart';

class const EarthquakeHistoryAreaSelectionResolver({
  final EarthquakeIntensityAreaFilter filter =
      const EarthquakeIntensityAreaFilter(),
}) {
  static const regionLabelSourceLayerId = 'areaForecastLocalELabel';
  static const cityLabelSourceLayerId = 'areaInformationCityQuakeLabel';
  static const _layerIdPrefix = 'eq-history-';

  ({String code, bool isCity, Geographic point})? fromLabelHits({
    required List<RenderedFeature> hits,
    required Geographic tapPoint,
  }) {
    for (final hit in hits) {
      if (hit.layerId?.startsWith(_layerIdPrefix) != true) {
        continue;
      }
      final isCity = switch (hit.sourceLayer) {
        cityLabelSourceLayerId => true,
        regionLabelSourceLayerId => false,
        _ => null,
      };
      if (isCity == null) {
        continue;
      }
      if (hit.properties[isCity ? 'regioncode' : 'code']
          case final String code) {
        return (
          code: code,
          isCity: isCity,
          point: switch (hit.geometry) {
            Point(:final position) => Geographic(
              lon: position.x,
              lat: position.y,
            ),
            _ => tapPoint,
          },
        );
      }
    }
    return null;
  }

  EarthquakeHistoryHypocenterSelection? hypocenterFromHits({
    required List<RenderedFeature> hits,
    required Set<String> hypocenterLayerIds,
    required Set<String> markerLayerIds,
    required List<EarthquakeHistoryHypocenterPoint> points,
    required Geographic tapPoint,
  }) {
    final hit = hits.firstWhereOrNull(
      (hit) =>
          hypocenterLayerIds.contains(hit.layerId) ||
          markerLayerIds.contains(hit.layerId),
    );
    if (hit == null || !hypocenterLayerIds.contains(hit.layerId)) {
      return null;
    }
    final target = switch (hit.geometry) {
      Point(:final position) => Geographic(lon: position.x, lat: position.y),
      _ => tapPoint,
    };
    final nearest = minBy(
      points,
      (point) =>
          (point.latitude - target.lat).abs() +
          (point.longitude - target.lon).abs(),
    );
    return switch (nearest) {
      (:final latitude, :final longitude, :final index) =>
        EarthquakeHistoryHypocenterSelection(
          point: Geographic(lon: longitude, lat: latitude),
          index: index,
        ),
      null => null,
    };
  }

  EarthquakeHistoryAreaSelection resolve({
    required Earthquake earthquake,
    required String code,
    required bool isCity,
    required Geographic point,
    required JmaMap_JmaMapData mapData,
    required bool showingLpgmIntensity,
    required ShindoDbIntensityTree? dbTree,
    String? name,
  }) {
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
        maxShindoDbClass: maxShindoDbClass(
          tree: tree,
          code: code,
          isCity: isCity,
        ),
      ),
      null when showingLpgmIntensity => EarthquakeHistoryAreaSelection(
        code: code,
        name: resolvedName,
        isCity: isCity,
        point: point,
        maxLpgmIntensity: maxLpgmIntensity(
          earthquake: earthquake,
          code: code,
          isCity: isCity,
        ),
      ),
      null => EarthquakeHistoryAreaSelection(
        code: code,
        name: resolvedName,
        isCity: isCity,
        point: point,
        maxIntensity: maxIntensity(
          earthquake: earthquake,
          code: code,
          isCity: isCity,
        ),
      ),
    };
  }

  ShindoDbIntensityClass? maxShindoDbClass({
    required ShindoDbIntensityTree tree,
    required String code,
    required bool isCity,
  }) => maxBy(
    filter
        .filterDatabase(tree: tree, code: code, isCity: isCity)
        .tree
        .entries
        .where((entry) => entry.value.isNotEmpty)
        .map((entry) => entry.key),
    (cls) => cls.orderIndex,
  );

  JmaLpgmIntensity? maxLpgmIntensity({
    required Earthquake earthquake,
    required String code,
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

  JmaIntensity? maxIntensity({
    required Earthquake earthquake,
    required String code,
    required bool isCity,
  }) {
    final intensity = earthquake.intensity;
    if (intensity == null) {
      return null;
    }
    return isCity
        ? intensity.intensityTree.values.flattened
              .expand((prefecture) => prefecture.cities)
              .firstWhereOrNull((city) => city.city.code == code)
              ?.maxIntensity
        : intensity.regions.values.flattened
              .firstWhereOrNull((region) => region.region.code == code)
              ?.maxIntensity;
  }

  bool isSameTarget(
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
    (
      EarthquakeHistoryHypocenterSelection(point: final a),
      EarthquakeHistoryHypocenterSelection(point: final b),
    ) =>
      a == b,
    _ => false,
  };
}
