import 'dart:async';
import 'dart:convert';

import 'package:eqmonitor/core/component/badge/hypocenter_index_badge_map_image.dart';
import 'package:eqmonitor/core/component/badge/hypocenter_index_badge_slot_resolver.dart';
import 'package:eqmonitor/core/gen/assets.gen.dart';
import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/core/util/map/remove_map_style_resources.dart';
import 'package:eqmonitor/feature/eew/data/model/eew_telegram_item.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';

class const EewHypocenterLayer({
  required final List<EewTelegramItem> eews,
  final Map<String, int> indexByEventId = const {},
  final bool enableBlink = false,
  super.key,
}) extends HookConsumerWidget {
  static const ({String index, String lowPrecise, String normal}) sourceId = (
    normal: 'eew-hypocenter-normal',
    lowPrecise: 'eew-hypocenter-low-precise',
    index: 'eew-hypocenter-index',
  );
  static const ({String index, String lowPrecise, String normal}) layerId = (
    normal: 'eew-hypocenter-normal',
    lowPrecise: 'eew-hypocenter-low-precise',
    index: 'eew-hypocenter-index',
  );
  static const indexBadge = HypocenterIndexBadgeMapImage(
    idPrefix: 'eew-hypocenter-index-',
  );
  static const _iconSize = Expression<num>.raw([
    'interpolate',
    ['linear'],
    ['zoom'],
    3,
    0.15,
    20,
    0.4,
  ]);
  static const _emptyFeatureCollection =
      '{"type":"FeatureCollection","features":[]}';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styleController = MapController.maybeOf(context)?.style;

    final isInitialized = useRef(false);
    final registeredIndexes = useRef(<int>{});
    final enqueue = useMapOperationQueue();

    // 点滅制御
    final isVisible = useState(true);
    useEffect(() {
      if (!enableBlink) {
        isVisible.value = true;
        return null;
      }
      final timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
        isVisible.value = !isVisible.value;
      });
      return timer.cancel;
      // isVisible はこのTimer自身がトグルする値。keysに入れると500msごとに
      // Timerが破棄・再生成され点滅が破綻するため、意図的に含めない。
      // ignore_keys: isVisible.value
    }, [enableBlink]);

    final iconOpacity = isVisible.value ? 1.0 : 0.5;
    final geoJson = useMemoized(
      () => const EewHypocenterGeoJsonBuilder().build(
        eews: eews,
        indexByEventId: indexByEventId,
        opacity: iconOpacity,
      ),
      [eews, indexByEventId, iconOpacity],
    );

    // init操作の実行時点で最新のデータを使えるよう、Refに退避しておく。
    final latestGeoJson = useRef(geoJson);
    latestGeoJson.value = geoJson;

    Future<void> apply(
      StyleController styleController,
      EewHypocenterGeoJson data,
    ) async {
      for (final index in data.indexes.difference(registeredIndexes.value)) {
        await indexBadge.add(styleController: styleController, index: index);
        registeredIndexes.value = {...registeredIndexes.value, index};
      }
      await (
        styleController.sources.updateGeoJsonData(
          sourceId.normal,
          .text(data.normal),
        ),
        styleController.sources.updateGeoJsonData(
          sourceId.lowPrecise,
          .text(data.lowPrecise),
        ),
        styleController.sources.updateGeoJsonData(
          sourceId.index,
          .text(data.index),
        ),
      ).wait;
    }

    useEffect(() {
      if (styleController == null) {
        return null;
      }

      unawaited(
        enqueue(() async {
          await (
            styleController.addImageFromAssets(
              id: 'normal-hypocenter',
              asset: Assets.images.map.normalHypocenter.path,
            ),
            styleController.addImageFromAssets(
              id: 'low-precise-hypocenter',
              asset: Assets.images.map.lowPreciseHypocenter.path,
            ),
          ).wait;

          await [
            for (final id in [
              sourceId.normal,
              sourceId.lowPrecise,
              sourceId.index,
            ])
              styleController.sources.add(
                GeoJsonSource.data(
                  id: id,
                  data: const .text(_emptyFeatureCollection),
                ),
              ),
          ].wait;

          await (
            styleController.layers.add(
              SymbolStyleLayer(
                id: layerId.normal,
                sourceId: sourceId.normal,
                iconAllowOverlap: const .literal(true),
                iconIgnorePlacement: const .literal(true),
                iconImage: const .literal('normal-hypocenter'),
                iconSize: _iconSize,
                iconOpacity: const .raw(['get', 'opacity']),
              ),
              belowLayerId: BaseLayer.markerUpperAnchor.name,
            ),
            styleController.layers.add(
              SymbolStyleLayer(
                id: layerId.lowPrecise,
                sourceId: sourceId.lowPrecise,
                iconAllowOverlap: const .literal(true),
                iconIgnorePlacement: const .literal(true),
                iconImage: const .literal('low-precise-hypocenter'),
                iconSize: _iconSize,
                iconOpacity: const .raw(['get', 'opacity']),
              ),
              belowLayerId: BaseLayer.markerUpperAnchor.name,
            ),
          ).wait;
          // 番号は近接した震源のアイコンにも隠れないよう、アイコンの層より後に重ねる。
          await styleController.layers.add(
            SymbolStyleLayer(
              id: layerId.index,
              sourceId: sourceId.index,
              iconAllowOverlap: const .literal(true),
              iconIgnorePlacement: const .literal(true),
              iconImage: indexBadge.iconImage,
              iconSize: _iconSize,
              iconOffset: HypocenterIndexBadgeMapImage.iconOffset,
              iconOpacity: const .raw(['get', 'opacity']),
            ),
            belowLayerId: BaseLayer.markerUpperAnchor.name,
          );
          isInitialized.value = true;
          await apply(styleController, latestGeoJson.value);
        }),
      );

      return () {
        unawaited(
          enqueue(() {
            isInitialized.value = false;
            final indexes = registeredIndexes.value;
            registeredIndexes.value = {};
            return MapStyleResourceRemover.remove(
              styleController: styleController,
              layerIds: [layerId.index, layerId.normal, layerId.lowPrecise],
              sourceIds: [
                sourceId.index,
                sourceId.normal,
                sourceId.lowPrecise,
              ],
              imageIds: [
                'normal-hypocenter',
                'low-precise-hypocenter',
                for (final index in indexes) indexBadge.imageId(index),
              ],
            );
          }),
        );
      };
      // Assets は flutter_gen の静的クラス、BaseLayer は静的メンバ参照、
      // latestGeoJson・registeredIndexes・isInitialized は useRef、apply はそれらだけを参照する。
      // いずれもビルド間で変化しない。
      // ignore_keys: Assets, BaseLayer, latestGeoJson, apply
    }, [styleController]);

    useEffect(() {
      if (styleController == null || !isInitialized.value) {
        return null;
      }
      unawaited(enqueue(() => apply(styleController, geoJson)));
      return null;
      // apply は useRef だけを参照するため、geoJson の変化で更新すれば足りる。
      // ignore_keys: apply
    }, [styleController, geoJson]);

    return const SizedBox.shrink();
  }
}

typedef EewHypocenterGeoJson = ({
  String normal,
  String lowPrecise,
  String index,
  Set<int> indexes,
});

class const EewHypocenterGeoJsonBuilder() {
  EewHypocenterGeoJson build({
    required List<EewTelegramItem> eews,
    required Map<String, int> indexByEventId,
    required double opacity,
  }) {
    final visible = [
      for (final eew in eews)
        if ((eew.isCanceled, eew.hypocenter) case (
          false,
          EewHypocenterInfo(:final latitude?, :final longitude?),
        ))
          (eew: eew, coordinates: [longitude, latitude]),
    ];
    final indexed = [
      for (final item in visible)
        if (indexByEventId[item.eew.eventId] case final index?)
          (coordinates: item.coordinates, index: index),
    ];
    final slots = const HypocenterIndexBadgeSlotResolver().resolve([
      for (final item in indexed)
        (
          index: item.index,
          latitude: item.coordinates[1],
          longitude: item.coordinates[0],
        ),
    ]);
    return (
      normal: featureCollection([
        for (final item in visible)
          if (!item.eew.isLowPreciseHypocenter)
            feature(item.coordinates, {
              'magnitude': item.eew.hypocenter?.magnitude,
              'depth': item.eew.hypocenter?.depth,
              'opacity': opacity,
            }),
      ]),
      lowPrecise: featureCollection([
        for (final item in visible)
          if (item.eew.isLowPreciseHypocenter)
            feature(item.coordinates, {
              'magnitude': item.eew.hypocenter?.magnitude,
              'depth': item.eew.hypocenter?.depth,
              'opacity': opacity,
            }),
      ]),
      index: featureCollection([
        for (final item in indexed)
          feature(item.coordinates, {
            'index': item.index,
            HypocenterIndexBadgeMapImage.slotProperty:
                (slots[item.index] ?? HypocenterIndexBadgeSlot.top).name,
            'opacity': opacity,
          }),
      ]),
      indexes: {for (final item in indexed) item.index},
    );
  }

  String featureCollection(List<Map<String, dynamic>> features) =>
      jsonEncode({'type': 'FeatureCollection', 'features': features});

  Map<String, dynamic> feature(
    List<double> coordinates,
    Map<String, dynamic> properties,
  ) => {
    'type': 'Feature',
    'geometry': {'type': 'Point', 'coordinates': coordinates},
    'properties': properties,
  };
}
