import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/feature/intensity_history/data/model/city_max_intensity_entry.dart';
import 'package:eqmonitor/feature/intensity_history/ui/layer/intensity_city_icon_layer.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:flutter_test/flutter_test.dart';

CityMaxIntensityEntry _entry(String cityCode, JmaIntensity intensity) =>
    CityMaxIntensityEntry(cityCode: cityCode, intensity: intensity);

void main() {
  const builder = IntensityCityIconLayerBuilder();

  test('ラベルとアイコンのレイヤーをそれぞれ震度の小さい順に、ラベルを下にして返す', () {
    final layers = builder.build(
      cityMaxIntensities: [
        _entry('0110100', JmaIntensity.fiveLower),
        _entry('0410000', JmaIntensity.four),
        _entry('0420100', JmaIntensity.fiveLower),
      ],
      cityNames: const {
        '0110100': '札幌市中央区',
        '0410000': '仙台市',
        '0420100': '石巻市',
      },
      iconPixelRatio: 3,
    );

    expect(layers.map((entry) => entry.layer.id), [
      IntensityCityIconLayerBuilder.labelLayerIdOf(JmaIntensity.four),
      IntensityCityIconLayerBuilder.labelLayerIdOf(JmaIntensity.fiveLower),
      IntensityCityIconLayerBuilder.layerIdOf(JmaIntensity.four),
      IntensityCityIconLayerBuilder.layerIdOf(JmaIntensity.fiveLower),
    ]);
    expect(
      layers.map((entry) => entry.belowLayerId),
      everyElement(BaseLayer.areaIconAnchor.name),
    );

    final icon = layers.last.layer.toJson();
    expect(icon['source-layer'], 'areaInformationCityQuakeLabel');
    expect(icon['minzoom'], IntensityCityIconLayerBuilder.minZoom);
    expect(icon['filter'], [
      'in',
      ['get', 'regioncode'],
      [
        'literal',
        ['0110100', '0420100'],
      ],
    ]);
    final iconLayout = icon['layout']! as Map<String, Object?>;
    expect(iconLayout['icon-image'], 'JmaIntensity.filled.fiveLower');
    expect(iconLayout['icon-allow-overlap'], true);
    expect(iconLayout['icon-ignore-placement'], false);

    final label = layers[1].layer.toJson();
    expect(label['source-layer'], 'areaInformationCityQuakeLabel');
    expect(label['minzoom'], IntensityCityIconLayerBuilder.minZoom);
    final labelLayout = label['layout']! as Map<String, Object?>;
    expect(labelLayout['text-field'], [
      'match',
      ['get', 'regioncode'],
      '0110100',
      '札幌市中央区',
      '0420100',
      '石巻市',
      '',
    ]);
    expect(labelLayout['text-allow-overlap'], false);
  });

  test('名前が分からない市区町村にはラベルを出さない', () {
    final layers = builder.build(
      cityMaxIntensities: [_entry('0110100', JmaIntensity.three)],
      cityNames: const {},
      iconPixelRatio: 3,
    );

    expect(layers.map((entry) => entry.layer.id), [
      IntensityCityIconLayerBuilder.layerIdOf(JmaIntensity.three),
    ]);
  });

  test('同じ市区町村が複数あれば最大震度のレイヤーだけに含める', () {
    final layers = builder.build(
      cityMaxIntensities: [
        _entry('0110100', JmaIntensity.three),
        _entry('0110100', JmaIntensity.sixLower),
      ],
      cityNames: const {'0110100': '札幌市中央区'},
      iconPixelRatio: 3,
    );

    expect(layers.map((entry) => entry.layer.id), [
      IntensityCityIconLayerBuilder.labelLayerIdOf(JmaIntensity.sixLower),
      IntensityCityIconLayerBuilder.layerIdOf(JmaIntensity.sixLower),
    ]);
  });

  test('最大震度が空なら何も返さない', () {
    expect(
      builder.build(
        cityMaxIntensities: const [],
        cityNames: const {},
        iconPixelRatio: 3,
      ),
      isEmpty,
    );
  });

  test('管理対象のレイヤー ID は全震度分のラベルとアイコンを持つ', () {
    expect(
      IntensityCityIconLayerBuilder.layerIds,
      hasLength(JmaIntensity.values.length * 2),
    );
  });
}
