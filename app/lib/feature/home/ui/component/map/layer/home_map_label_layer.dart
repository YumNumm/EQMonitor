import 'dart:async';

import 'package:eqmonitor/core/hook/use_map_operation_queue.dart';
import 'package:eqmonitor/feature/home/data/model/home_map_label_parameter.dart';
import 'package:eqmonitor/feature/home/data/notifier/home_map_label_parameter_notifier.dart';
import 'package:eqmonitor/feature/map/ui/area_name_text_field_builder.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';

typedef _LabelTextFields = ({List<Object> region, List<Object> city});

class const HomeMapLabelLayer({super.key}) extends HookConsumerWidget {
  static const _regionLabelLayerId = 'home-map-region-label';
  static const _cityLabelLayerId = 'home-map-city-label';
  static const _textFieldBuilder = AreaNameTextFieldBuilder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final styleController = MapController.maybeOf(context)?.style;
    final paramAsync = ref.watch(homeMapLabelParameterProvider);
    final param = paramAsync.value ?? const HomeMapLabelParameter();
    final prefectures = ref.watch(
      parameterSetProvider.select(
        (value) => value.value?.earthquake.prefectures,
      ),
    );
    final textFields = useMemoized(() {
      final regions = [
        for (final prefecture in prefectures ?? const []) ...prefecture.regions,
      ];
      return (
        region: _textFieldBuilder.build(
          codeProperty: 'code',
          namesByCode: {
            for (final region in regions) region.code: region.name.ja,
          },
        ),
        city: _textFieldBuilder.build(
          codeProperty: 'regioncode',
          namesByCode: {
            for (final region in regions)
              for (final city in region.cities) city.code: city.name.ja,
          },
        ),
      );
    }, [prefectures]);

    final isInitialized = useRef(false);
    final latestParam = useRef(param);
    latestParam.value = param;
    final latestTextFields = useRef(textFields);
    latestTextFields.value = textFields;
    final enqueue = useMapOperationQueue();

    useEffect(() {
      if (styleController == null) {
        return null;
      }

      unawaited(
        enqueue(() async {
          await _addLayers(
            styleController: styleController,
            param: latestParam.value,
            textFields: latestTextFields.value,
          );
          isInitialized.value = true;
        }),
      );

      return () {
        unawaited(
          enqueue(() async {
            for (final id in [_regionLabelLayerId, _cityLabelLayerId]) {
              try {
                await styleController.layers.remove(id);
              } on Exception catch (_) {}
            }
          }),
        );
      };
    }, [styleController]);

    useEffect(() {
      if (styleController == null || !isInitialized.value) {
        return null;
      }
      unawaited(
        enqueue(
          () => _updateLayers(
            styleController: styleController,
            param: param,
            textFields: textFields,
          ),
        ),
      );
      return null;
    }, [styleController, param, textFields]);

    return const SizedBox.shrink();
  }

  static Future<void> _addLayers({
    required StyleController styleController,
    required HomeMapLabelParameter param,
    required _LabelTextFields textFields,
  }) async {
    if (param.showRegionLabel) {
      await styleController.layers.add(
        SymbolStyleLayer(
          id: _regionLabelLayerId,
          sourceId: 'eqmonitor_map',
          sourceLayerId: 'areaForecastLocalE',
          minZoom: param.regionLabelMinZoom,
          textField: .raw(textFields.region),
          textSize: .literal(param.regionTextSize),
          textFont: const .literal(['Noto Sans CJK JP Bold']),
          textAllowOverlap: const .literal(false),
          textIgnorePlacement: const .literal(false),
          textColor: const .literal(Color(0xFFFFFFFF)),
          textHaloColor: const .literal(Color(0xFF000000)),
          textHaloWidth: .literal(param.textHaloWidth),
        ),
      );
    }

    if (param.showCityLabel) {
      await styleController.layers.add(
        SymbolStyleLayer(
          id: _cityLabelLayerId,
          sourceId: 'eqmonitor_map',
          sourceLayerId: 'areaInformationCityQuake',
          minZoom: param.cityLabelMinZoom,
          textField: .raw(textFields.city),
          textSize: .literal(param.cityTextSize),
          textFont: const .literal(['Noto Sans CJK JP Regular']),
          textAllowOverlap: const .literal(false),
          textIgnorePlacement: const .literal(false),
          textColor: const .literal(Color(0xFFFFFFFF)),
          textHaloColor: const .literal(Color(0xFF000000)),
          textHaloWidth: .literal(param.textHaloWidth),
        ),
      );
    }
  }

  static Future<void> _updateLayers({
    required StyleController styleController,
    required HomeMapLabelParameter param,
    required _LabelTextFields textFields,
  }) async {
    for (final id in [_regionLabelLayerId, _cityLabelLayerId]) {
      try {
        await styleController.layers.remove(id);
      } on Exception catch (_) {}
    }
    await _addLayers(
      styleController: styleController,
      param: param,
      textFields: textFields,
    );
  }
}
