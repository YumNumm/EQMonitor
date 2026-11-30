import 'dart:ui' as ui;

import 'package:eqmonitor/core/component/badge/hypocenter_index_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maplibre/maplibre.dart';

class const HypocenterIndexBadgeMapImage({required final String idPrefix}) {
  // 震源アイコン画像（300px・pixelRatio 1）と同じ座標系の値。
  // アイコンと同じ icon-size を使うと、icon-offset もアイコンと同じ倍率で伸縮する。
  // 震源アイコンは中心から約115px の範囲に収まるため、バッジ（130px）はその外側に置く。
  static const badgeSize = 130.0;
  static const slotProperty = 'slot';
  static const iconOffset = Expression<Offset>.raw([
    'match',
    ['get', slotProperty],
    'right',
    [
      'literal',
      [195, 0],
    ],
    'left',
    [
      'literal',
      [-195, 0],
    ],
    'bottom',
    [
      'literal',
      [0, 188],
    ],
    [
      'literal',
      [0, -188],
    ],
  ]);
  static const _maxScreenSize = 52.0;

  String imageId(int index) => '$idPrefix$index';

  Expression<String> get iconImage => Expression.raw([
    'concat',
    idPrefix,
    [
      'to-string',
      ['get', 'index'],
    ],
  ]);

  Future<void> add({
    required StyleController styleController,
    required int index,
  }) async {
    final devicePixelRatio =
        ui.PlatformDispatcher.instance.views.first.devicePixelRatio;
    final rasterSize = (_maxScreenSize * devicePixelRatio).ceil();
    final recorder = ui.PictureRecorder();
    const HypocenterIndexBadgePainter().paint(
      canvas: Canvas(recorder),
      index: '$index',
      rect: Offset.zero & Size.square(rasterSize.toDouble()),
    );
    final picture = recorder.endRecording();
    final image = await picture.toImage(rasterSize, rasterSize);
    picture.dispose();
    try {
      await styleController.addImageFromUiImage(
        id: imageId(index),
        image: image,
        pixelRatio: rasterSize / badgeSize,
      );
    } finally {
      image.dispose();
    }
  }
}
