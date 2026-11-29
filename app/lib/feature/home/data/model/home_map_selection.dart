import 'package:maplibre/maplibre.dart';

sealed class const HomeMapSelection();

class const HomeMapKmoniStationSelection({
  required final String name,
  required final Geographic point,
}) extends HomeMapSelection {
  @override
  bool operator ==(Object other) =>
      other is HomeMapKmoniStationSelection &&
      other.name == name &&
      other.point == point;

  @override
  int get hashCode => Object.hash(name, point);
}

class const HomeMapEewRegionSelection({
  required final String code,
  required final String name,
  required final Geographic point,
}) extends HomeMapSelection {
  @override
  bool operator ==(Object other) =>
      other is HomeMapEewRegionSelection && other.code == code;

  @override
  int get hashCode => code.hashCode;
}
