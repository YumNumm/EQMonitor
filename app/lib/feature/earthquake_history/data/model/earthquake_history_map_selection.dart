import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/core/model/intensity/jma_lpgm_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/lpgm_intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_class.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_tree.dart';
import 'package:maplibre/maplibre.dart';

sealed class const EarthquakeHistoryMapSelection() {
  Geographic get point;
}

class const EarthquakeHistoryShindoDbStationSelection({
  required final ShindoDbStationNode station,
  required final Geographic point,
}) extends EarthquakeHistoryMapSelection;

class const EarthquakeHistoryJmaStationSelection({
  required final StationLpgmIntensityNode station,
  required final bool showingLpgmIntensity,
}) extends EarthquakeHistoryMapSelection {
  @override
  Geographic get point => Geographic(
    lon: station.station.location.lon,
    lat: station.station.location.lat,
  );
}

class const EarthquakeHistoryAreaSelection({
  required final String code,
  required final String name,
  required final bool isCity,
  required final Geographic point,
  final JmaIntensity? maxIntensity,
  final JmaLpgmIntensity? maxLpgmIntensity,
  final ShindoDbIntensityClass? maxShindoDbClass,
}) extends EarthquakeHistoryMapSelection;

class const EarthquakeHistoryHypocenterSelection({
  required final Geographic point,
  required final int? index,
}) extends EarthquakeHistoryMapSelection;
