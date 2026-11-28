import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const AreaLabelLayerBuilder() {
  static const double iconLogicalRadius = 25;
  static const double textSize = 11;
  static const double gap = 3;

  SymbolStyleLayer? build({
    required String id,
    required String sourceId,
    required String sourceLayerId,
    required String codeProperty,
    required List<String> codes,
    required Map<String, String> namesByCode,
    required double iconSize,
    required double iconPixelRatio,
    double minZoom = 0,
    double maxZoom = 24,
  }) {
    final names = <Object>[];
    final labeledCodes = <String>[];
    for (final code in codes.toSet()) {
      final name = namesByCode[code];
      if (name == null || name.isEmpty) {
        continue;
      }
      labeledCodes.add(code);
      names
        ..add(code)
        ..add(name);
    }
    if (labeledCodes.isEmpty) {
      return null;
    }
    // アイコン画像は論理 50px を端末のピクセル比で拡大した実寸で登録される。
    final radialOffset =
        (iconLogicalRadius * iconPixelRatio * iconSize + gap) / textSize;
    return SymbolStyleLayer(
      id: id,
      sourceId: sourceId,
      sourceLayerId: sourceLayerId,
      filter: .raw([
        'in',
        ['get', codeProperty],
        ['literal', labeledCodes],
      ]),
      minZoom: minZoom,
      maxZoom: maxZoom,
      // 点層は区域コードしか持たないため、名前はアプリ側のデータから引く。
      textField: .raw([
        'match',
        ['get', codeProperty],
        ...names,
        '',
      ]),
      textFont: const .literal(['Noto Sans CJK JP Bold']),
      textSize: const .literal(textSize),
      textVariableAnchor: const .literal([.left, .right, .top, .bottom]),
      textRadialOffset: .literal(radialOffset),
      textJustify: const .literal(.auto),
      textMaxWidth: const .literal(30),
      textAllowOverlap: const .literal(false),
      textIgnorePlacement: const .literal(false),
      textColor: const .literal(Color(0xFFFFFFFF)),
      textHaloColor: const .literal(Color(0xFF000000)),
      textHaloWidth: const .literal(1),
    );
  }
}
