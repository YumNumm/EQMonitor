import 'dart:async';

import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/core/provider/log/talker.dart';
import 'package:eqmonitor/core/util/map/replace_map_style_layers.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_selection.dart';
import 'package:eqmonitor/feature/intensity_history/ui/layer/intensity_fill_layer_builder.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistorySelectedAreaLayer({
  required final EarthquakeHistoryAreaSelection? selection,
  super.key,
}) extends HookWidget {
  @override
  Widget build(BuildContext context) {
    final styleController = MapController.maybeOf(context)?.style;
    final colorScheme = Theme.of(context).colorScheme;
    final isDarkMode = colorScheme.brightness == .dark;
    final lineColor = colorScheme.primary.withValues(alpha: 1);
    final haloColor = isDarkMode
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    final enqueue = useMapOperationQueue();
    const builder = EarthquakeHistorySelectedAreaLayerBuilder();

    final selectedArea = (selection?.code, selection?.isCity);
    final latestSelection = useRef(selection);
    latestSelection.value = selection;

    useEffect(
      () {
        final controller = styleController;
        if (controller == null) {
          return null;
        }
        unawaited(
          enqueue(() async {
            try {
              await MapStyleLayerReplacer.replace(
                styleController: controller,
                layerIds: EarthquakeHistorySelectedAreaLayerBuilder.layerIds,
                layers: builder.build(
                  selection: latestSelection.value,
                  lineColor: lineColor,
                  haloColor: haloColor,
                ),
              );
            } on Object catch (error, stackTrace) {
              talker.handle(error, stackTrace);
            }
          }),
        );
        return () => unawaited(
          enqueue(() async {
            for (final id
                in EarthquakeHistorySelectedAreaLayerBuilder
                    .layerIds
                    .reversed) {
              try {
                await controller.layers.remove(id);
              } on Object catch (error, stackTrace) {
                talker.handle(error, stackTrace);
              }
            }
          }),
        );
      },
      [styleController, lineColor, haloColor, enqueue],
    );

    useEffect(
      () {
        final controller = styleController;
        if (controller == null) {
          return null;
        }
        unawaited(
          enqueue(() async {
            final (:region, :city) = builder.filters(latestSelection.value);
            for (final (id, filter) in [
              (
                EarthquakeHistorySelectedAreaLayerBuilder.regionHaloLayerId,
                region,
              ),
              (
                EarthquakeHistorySelectedAreaLayerBuilder.regionLineLayerId,
                region,
              ),
              (EarthquakeHistorySelectedAreaLayerBuilder.cityHaloLayerId, city),
              (EarthquakeHistorySelectedAreaLayerBuilder.cityLineLayerId, city),
            ]) {
              try {
                controller.layers[id]?.filter = .raw(filter);
              } on Object catch (error, stackTrace) {
                talker.handle(error, stackTrace);
              }
            }
          }),
        );
        return null;
      },
      [styleController, selectedArea, enqueue],
    );

    return const SizedBox.shrink();
  }
}

class const EarthquakeHistorySelectedAreaLayerBuilder() {
  static const sourceId = 'eqmonitor_map';
  static const regionSourceLayerId = 'areaForecastLocalE';
  static const citySourceLayerId = 'areaInformationCityQuake';
  static const regionHaloLayerId = 'eq-history-selected-region-halo';
  static const regionLineLayerId = 'eq-history-selected-region-line';
  static const cityHaloLayerId = 'eq-history-selected-city-halo';
  static const cityLineLayerId = 'eq-history-selected-city-line';
  static const layerIds = [
    regionHaloLayerId,
    regionLineLayerId,
    cityHaloLayerId,
    cityLineLayerId,
  ];

  List<MapStyleLayerEntry> build({
    required EarthquakeHistoryAreaSelection? selection,
    required Color lineColor,
    required Color haloColor,
  }) {
    final (:region, :city) = filters(selection);
    LineStyleLayer line({
      required String id,
      required String sourceLayerId,
      required List<Object> filter,
      required Color color,
      required double width,
      required double opacity,
    }) => LineStyleLayer(
      id: id,
      sourceId: sourceId,
      sourceLayerId: sourceLayerId,
      filter: .raw(filter),
      cap: const .literal(.round),
      join: const .literal(.round),
      color: .literal(color),
      width: .literal(width),
      opacity: .literal(opacity),
    );

    return [
      for (final layer in [
        line(
          id: regionHaloLayerId,
          sourceLayerId: regionSourceLayerId,
          filter: region,
          color: haloColor,
          width: IntensityFillLayerBuilder.selectedCityHaloWidth,
          opacity: 0.9,
        ),
        line(
          id: regionLineLayerId,
          sourceLayerId: regionSourceLayerId,
          filter: region,
          color: lineColor,
          width: IntensityFillLayerBuilder.selectedCityLineWidth,
          opacity: 1,
        ),
        line(
          id: cityHaloLayerId,
          sourceLayerId: citySourceLayerId,
          filter: city,
          color: haloColor,
          width: IntensityFillLayerBuilder.selectedCityHaloWidth,
          opacity: 0.9,
        ),
        line(
          id: cityLineLayerId,
          sourceLayerId: citySourceLayerId,
          filter: city,
          color: lineColor,
          width: IntensityFillLayerBuilder.selectedCityLineWidth,
          opacity: 1,
        ),
      ])
        (layer: layer, belowLayerId: BaseLayer.markerBackgroundAnchor.name),
    ];
  }

  ({List<Object> region, List<Object> city}) filters(
    EarthquakeHistoryAreaSelection? selection,
  ) => (
    region: codeFilter('code', switch (selection) {
      EarthquakeHistoryAreaSelection(isCity: false, :final code) => code,
      _ => null,
    }),
    city: codeFilter('regioncode', switch (selection) {
      EarthquakeHistoryAreaSelection(isCity: true, :final code) => code,
      _ => null,
    }),
  );

  List<Object> codeFilter(String property, String? code) => [
    'in',
    ['get', property],
    [
      'literal',
      [?code],
    ],
  ];
}
