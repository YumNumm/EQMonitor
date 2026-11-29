import 'package:eqmonitor/core/component/intenisty/jma_intensity_icon.dart';
import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/feature/map/ui/map_icon_legend.dart';
import 'package:material_ui/material_ui.dart';

class const IntensityHistoryLegend({super.key}) extends StatelessWidget {
  static const List<JmaIntensity> _levels = [
    JmaIntensity.seven,
    JmaIntensity.sixUpper,
    JmaIntensity.sixLower,
    JmaIntensity.fiveUpper,
    JmaIntensity.fiveLower,
    JmaIntensity.four,
    JmaIntensity.three,
    JmaIntensity.two,
    JmaIntensity.one,
    JmaIntensity.zero,
  ];

  @override
  Widget build(BuildContext context) {
    return MapIconLegend(
      label: '震度',
      entries: [
        for (final level in _levels)
          (
            label: '震度${level.mainText}${level.suffix}',
            borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 4),
            icon: JmaIntensityIcon(
              intensity: level,
              type: .filled,
              size: MapIconLegend.iconSize,
            ),
          ),
      ],
    );
  }
}
