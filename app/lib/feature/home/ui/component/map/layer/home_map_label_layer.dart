import 'dart:async';

import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/feature/home/data/model/home_map_label_parameter.dart';
import 'package:eqmonitor/feature/home/data/notifier/home_map_label_parameter_notifier.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/home_map_label_layer_builder.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:eqmonitor/feature/region_selection/data/provider/region_map_metadata_provider.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const HomeMapLabelLayer({super.key}) extends HookConsumerWidget {
  static const _builder = HomeMapLabelLayerBuilder();
  static const _layerIds = [
    HomeMapLabelLayerBuilder.regionLayerId,
    HomeMapLabelLayerBuilder.cityLayerId,
  ];
  static const _labelPointLayerIds = {
    'areaForecastLocalELabel',
    'areaInformationCityQuakeLabel',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styleController = MapController.maybeOf(context)?.style;
    final param =
        ref.watch(homeMapLabelParameterProvider).value ??
        const HomeMapLabelParameter();
    final prefectures = ref.watch(
      parameterSetProvider.select(
        (value) => value.value?.earthquake.prefectures,
      ),
    );
    // 点層は配信中の Asset Pack にまだ無いため、無ければ従来どおりポリゴン層に描く。
    final usesLabelPoints = switch (ref.watch(regionMapMetadataProvider)) {
      AsyncData(:final value) =>
        value.layers
            .map((layer) => layer.id)
            .toSet()
            .containsAll(_labelPointLayerIds),
      AsyncError() => false,
      _ => null,
    };
    final layers = useMemoized(
      () => usesLabelPoints == null
          ? const <SymbolStyleLayer>[]
          : _builder.build(
              param: param,
              prefectures: prefectures ?? const [],
              usesLabelPoints: usesLabelPoints,
            ),
      [param, prefectures, usesLabelPoints],
    );
    final enqueue = useMapOperationQueue();

    // 追加と削除を別の操作にすると、続けて作り直したときに前の削除が後の追加を消す。
    useEffect(() {
      if (styleController == null) {
        return null;
      }
      unawaited(
        enqueue(() async {
          for (final id in _layerIds) {
            await styleController.layers.remove(id);
          }
          for (final layer in layers) {
            await styleController.layers.add(
              layer,
              belowLayerId: BaseLayer.labelAnchor.name,
            );
          }
        }),
      );
      return null;
    }, [styleController, layers]);

    useEffect(() {
      if (styleController == null) {
        return null;
      }
      return () {
        unawaited(
          enqueue(() async {
            for (final id in _layerIds) {
              await styleController.layers.remove(id);
            }
          }),
        );
      };
    }, [styleController]);

    return const SizedBox.shrink();
  }
}
