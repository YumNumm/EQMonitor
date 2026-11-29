import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:eqmonitor/core/theme/model/map_colors.dart';
import 'package:eqmonitor/core/util/converter/color_converter.dart';
import 'package:eqmonitor/feature/map/data/repository/base_map_pmtiles_repository.dart';
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'map_style_util.g.dart';

@Riverpod(keepAlive: true)
MapStyleUtil mapStyleUtil(Ref ref) => MapStyleUtil(
  baseMapPmtilesRepository: ref.watch(baseMapPmtilesRepositoryProvider),
);

class MapStyleUtil({
  required BaseMapPmtilesRepository baseMapPmtilesRepository,
}) {
  final BaseMapPmtilesRepository _baseMapPmtilesRepository =
      baseMapPmtilesRepository;

  Future<String> _saveStyleJson(Map<String, dynamic> json) async {
    final jsonStr = jsonEncode(json);
    final hash = sha256.convert(utf8.encode(jsonStr)).toString();

    final dir = await getApplicationDocumentsDirectory();
    final documentDir = dir.path;
    final stylesDir = '$documentDir/styles';

    await Directory(stylesDir).create(recursive: true);
    final styleFile = File('$stylesDir/$hash.json');
    await styleFile.writeAsString(jsonStr);
    return styleFile.path;
  }

  Future<String> getStyle({required MapColors mapColors}) async {
    final mapSourceUrl = await _baseMapPmtilesRepository.resolveSourceUri();
    return _saveStyleJson(
      buildStyleJson(mapColors: mapColors, mapSourceUrl: mapSourceUrl),
    );
  }

  /// ベーススタイルの JSON を組み立てる。
  ///
  /// `layers` は [BaseLayer] の宣言順（下→上）と一致させる。
  static Map<String, dynamic> buildStyleJson({
    required MapColors mapColors,
    required String mapSourceUrl,
  }) {
    return {
      'version': 8,
      'name': 'EQMonitor Style',
      'glyphs': 'https://glyphs.geolonia.com/{fontstack}/{range}.pbf',
      'sources': {
        'eqmonitor_map': {'type': 'vector', 'url': mapSourceUrl},
      },
      'layers': [
        // 背景
        {
          'id': BaseLayer.background.name,
          'type': 'background',
          'paint': {'background-color': mapColors.background.toHexStringRGB()},
        },
        // 世界地図（塗りつぶし）
        {
          'id': BaseLayer.countriesFill.name,
          'type': 'fill',
          'source': 'eqmonitor_map',
          'source-layer': 'countries',
          'layout': {'visibility': 'visible'},
          'paint': {'fill-color': mapColors.worldLand.toHexStringRGB()},
        },
        // 世界地図（境界線）
        {
          'id': BaseLayer.countriesLine.name,
          'type': 'line',
          'source': 'eqmonitor_map',
          'source-layer': 'countries',
          'layout': {'visibility': 'visible'},
          'paint': {
            'line-color': mapColors.worldLine.toHexStringRGB(),
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              3,
              0.5,
              5.5,
              1,
            ],
          },
        },
        // 日本地図（塗りつぶし）- areaForecastLocalE
        {
          'id': BaseLayer.areaForecastLocalEFill.name,
          'type': 'fill',
          'source': 'eqmonitor_map',
          'source-layer': 'areaForecastLocalE',
          'paint': {'fill-color': mapColors.japanLand.toHexStringRGB()},
        },
        _anchor(BaseLayer.regionFillAnchor),
        // 緊急地震速報用区域（境界線）
        {
          'id': BaseLayer.areaForecastLocalEewLine.name,
          'type': 'line',
          'source': 'eqmonitor_map',
          'source-layer': 'areaForecastLocalEew',
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': mapColors.japanLine.toHexStringRGB(),
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              3,
              0.5,
              5.5,
              1,
            ],
          },
        },
        // 日本地図（境界線）- areaForecastLocalE
        {
          'id': BaseLayer.areaForecastLocalELine.name,
          'type': 'line',
          'source': 'eqmonitor_map',
          'source-layer': 'areaForecastLocalE',
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': mapColors.japanLine.toHexStringRGB(),
            'line-opacity': [
              'interpolate',
              ['linear'],
              ['zoom'],
              3,
              0,
              5,
              0.2,
              5.5,
              1,
            ],
            'line-width': 0.5,
          },
        },
        // 市区町村（境界線）
        {
          'id': BaseLayer.areaInformationCityQuakeLine.name,
          'type': 'line',
          'source': 'eqmonitor_map',
          'source-layer': 'areaInformationCityQuake',
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': mapColors.japanLine.toHexStringRGB(),
            'line-width': 0.5,
            'line-opacity': [
              'interpolate',
              ['linear'],
              ['zoom'],
              7,
              0,
              9.5,
              0.3,
            ],
          },
        },
        // 以降は、レイヤーWidgetが `belowLayerId` に指定する常設アンカー。
        // style 読み込み時点で必ず存在するため、Widget の初期化順・再追加の
        // タイミングに左右されずに描画順を固定できる。
        _anchor(BaseLayer.regionOverlayAnchor),
        _anchor(BaseLayer.labelAnchor),
        _anchor(BaseLayer.foregroundOverlayAnchor),
        _anchor(BaseLayer.markerBackgroundAnchor),
        _anchor(BaseLayer.areaIconAnchor),
        _anchor(BaseLayer.waveLineAnchor),
        _anchor(BaseLayer.markerLowerAnchor),
        _anchor(BaseLayer.markerUpperAnchor),
      ],
    };
  }

  static Map<String, dynamic> _anchor(BaseLayer layer) => {
    'id': layer.name,
    'type': 'background',
    'paint': {'background-opacity': 0},
  };
}

/// ベーススタイルが常に持つレイヤー。宣言順が描画順（下→上）。
///
/// `*Anchor` は描画されない挿入位置で、動的レイヤーは目的のアンカーを
/// `belowLayerId` に指定して追加する。別の Widget が追加するレイヤーを
/// 挿入位置に使うと、初期化順によっては存在せず追加に失敗するため使わない。
enum BaseLayer {
  background,
  countriesFill,
  countriesLine,
  areaForecastLocalEFill,

  /// 不透明な区域 fill の上限。S 波 fill はこれより上
  /// （[areaForecastLocalEewLine] の下）へ追加する。
  regionFillAnchor,
  areaForecastLocalEewLine,
  areaForecastLocalELine,
  areaInformationCityQuakeLine,

  /// 境界線より上に重ねる半透明の区域 fill の上限。
  regionOverlayAnchor,

  /// ホームの区域名・市区町村名ラベルの上限。観測点・P/S 波・震源マークより下に置く。
  labelAnchor,

  /// 強震モニタ観測点の上限。
  foregroundOverlayAnchor,

  /// マーカーの背面に置く線（震源誤差範囲・区域の線）の上限。
  markerBackgroundAnchor,

  /// 細分区域・市区町村の震度アイコンの上限。
  areaIconAnchor,

  /// P/S 波の線の上限。
  waveLineAnchor,

  /// 下側のマーカーの上限。
  markerLowerAnchor,

  /// 上側のマーカーの上限。
  markerUpperAnchor,
}
