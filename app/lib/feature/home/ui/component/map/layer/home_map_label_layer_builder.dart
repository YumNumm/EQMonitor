import 'package:eqmonitor/feature/home/data/model/home_map_label_parameter.dart';
import 'package:eqmonitor/feature/map/ui/area_label_rank_filter_builder.dart';
import 'package:eqmonitor/feature/map/ui/area_name_text_field_builder.dart';
import 'package:eqmonitor/feature/parameter/data/model/earthquake/earthquake_parameter.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const HomeMapLabelLayerBuilder() {
  static const regionLayerId = 'home-map-region-label';
  static const cityLayerId = 'home-map-city-label';
  static const _sourceId = 'eqmonitor_map';
  static const _textFieldBuilder = AreaNameTextFieldBuilder();
  static const _rankFilterBuilder = AreaLabelRankFilterBuilder();

  // 面積順（1 が最大）の rank をどこまで出すか。細分区域は188、市区町村は1894。
  // 市区町村は区域が画面上で一辺およそ 55px 以上になる rank まで出す。
  static const _regionMaxRank = 30;
  static const _regionRankSteps = [
    (zoom: 6.0, maxRank: 80),
    (zoom: 7.0, maxRank: 140),
    (zoom: 8.0, maxRank: 1 << 30),
  ];
  static const _cityMaxRank = 150;
  static const _cityRankSteps = [
    (zoom: 9.0, maxRank: 650),
    (zoom: 10.0, maxRank: 1350),
    (zoom: 11.0, maxRank: 1 << 30),
  ];

  List<SymbolStyleLayer> build({
    required HomeMapLabelParameter param,
    required List<EarthquakeParameterPrefectureItem> prefectures,
    required bool usesLabelPoints,
  }) {
    final regions = [
      for (final prefecture in prefectures) ...prefecture.regions,
    ];
    final regionNames = {
      for (final region in regions) region.code: region.name.ja,
    };
    final cityNames = {
      for (final region in regions)
        for (final city in region.cities) city.code: city.name.ja,
    };
    return [
      if (param.showRegionLabel)
        _layer(
          id: regionLayerId,
          polygonLayerId: 'areaForecastLocalE',
          codeProperty: 'code',
          namesByCode: regionNames,
          maxRank: _regionMaxRank,
          rankSteps: _regionRankSteps,
          usesLabelPoints: usesLabelPoints,
          minZoom: param.regionLabelMinZoom,
          textSize: param.regionTextSize,
          font: 'Noto Sans CJK JP Bold',
          haloWidth: param.textHaloWidth,
        ),
      if (param.showCityLabel)
        _layer(
          id: cityLayerId,
          polygonLayerId: 'areaInformationCityQuake',
          codeProperty: 'regioncode',
          namesByCode: cityNames,
          maxRank: _cityMaxRank,
          rankSteps: _cityRankSteps,
          usesLabelPoints: usesLabelPoints,
          minZoom: param.cityLabelMinZoom,
          textSize: param.cityTextSize,
          font: 'Noto Sans CJK JP Regular',
          haloWidth: param.textHaloWidth,
        ),
    ];
  }

  SymbolStyleLayer _layer({
    required String id,
    required String polygonLayerId,
    required String codeProperty,
    required Map<String, String> namesByCode,
    required int maxRank,
    required List<({double zoom, int maxRank})> rankSteps,
    required bool usesLabelPoints,
    required double minZoom,
    required double textSize,
    required String font,
    required double haloWidth,
  }) => SymbolStyleLayer(
    id: id,
    sourceId: _sourceId,
    sourceLayerId: usesLabelPoints ? '${polygonLayerId}Label' : polygonLayerId,
    filter: usesLabelPoints
        ? .raw(_rankFilterBuilder.build(maxRank: maxRank, steps: rankSteps))
        : null,
    minZoom: minZoom,
    sortKey: usesLabelPoints
        ? const .raw(['get', AreaLabelRankFilterBuilder.rankProperty])
        : null,
    textField: .raw(
      usesLabelPoints
          ? _textFieldBuilder.forLabelPoints(
              codeProperty: codeProperty,
              namesByCode: namesByCode,
            )
          : _textFieldBuilder.forPolygons(
              codeProperty: codeProperty,
              namesByCode: namesByCode,
            ),
    ),
    textSize: .literal(textSize),
    textFont: .literal([font]),
    textAllowOverlap: const .literal(false),
    textIgnorePlacement: const .literal(false),
    textColor: const .literal(Color(0xFFFFFFFF)),
    textHaloColor: const .literal(Color(0xFF000000)),
    textHaloWidth: .literal(haloWidth),
  );
}
