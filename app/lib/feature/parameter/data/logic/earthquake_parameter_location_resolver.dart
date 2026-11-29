import 'package:eqmonitor/feature/parameter/data/model/earthquake/earthquake_parameter.dart';

class const EarthquakeParameterLocationResolver() {
  ({String prefecture, String city})? stationLocation({
    required List<EarthquakeParameterPrefectureItem> prefectures,
    required String stationCode,
  }) {
    for (final prefecture in prefectures) {
      for (final region in prefecture.regions) {
        for (final city in region.cities) {
          if (city.stations.any((station) => station.code == stationCode)) {
            return (prefecture: prefecture.name.ja, city: city.name.ja);
          }
        }
      }
    }
    return null;
  }

  ({String prefecture, String region})? regionLocation({
    required List<EarthquakeParameterPrefectureItem> prefectures,
    required String regionCode,
  }) {
    for (final prefecture in prefectures) {
      for (final region in prefecture.regions) {
        if (region.code == regionCode) {
          final prefectureName = prefecture.name.ja;
          final regionName = region.name.ja;
          return (
            prefecture: prefectureName,
            region:
                regionName.startsWith(prefectureName) &&
                    regionName.length > prefectureName.length
                ? regionName.substring(prefectureName.length)
                : regionName,
          );
        }
      }
    }
    return null;
  }

  String? areaKana({
    required List<EarthquakeParameterPrefectureItem> prefectures,
    required String code,
    required bool isCity,
  }) {
    for (final prefecture in prefectures) {
      for (final region in prefecture.regions) {
        if (!isCity && region.code == code) {
          return region.kana;
        }
        if (isCity) {
          for (final city in region.cities) {
            if (city.code == code) {
              return city.kana;
            }
          }
        }
      }
    }
    return null;
  }
}
