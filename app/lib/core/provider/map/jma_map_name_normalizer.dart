import 'package:extensions/extensions.dart';
import 'package:jma_map/jma_map.dart';

class const JmaMapNameNormalizer() {
  JmaMap normalize(JmaMap jmaMap) {
    for (final data in jmaMap.data) {
      for (final item in data.data) {
        if (item.hasProperty() && item.property.hasName()) {
          item.property.name = item.property.name.toHalfWidth;
        }
      }
    }
    return jmaMap;
  }
}
