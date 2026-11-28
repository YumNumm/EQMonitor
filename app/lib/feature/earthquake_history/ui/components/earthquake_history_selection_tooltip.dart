import 'package:eqmonitor/core/component/intenisty/jma_intensity_icon.dart';
import 'package:eqmonitor/core/component/intenisty/jma_lpgm_intensity_icon.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_selection.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_intensity_class_icon.dart';
import 'package:eqmonitor/feature/map/ui/map_anchored_tooltip.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistorySelectionTooltip({
  required final EarthquakeHistoryMapSelection selection,
  required final VoidCallback? onTap,
  super.key,
}) extends StatelessWidget {
  static const _iconSize = 32.0;

  @override
  Widget build(BuildContext context) {
    final (:leading, :title, :subtitle) = switch (selection) {
      EarthquakeHistoryShindoDbStationSelection(:final station) => (
        leading: <Widget>[
          ShindoDbIntensityClassIcon(
            intensityClass: station.record.intensityClass,
            size: _iconSize,
          ),
        ],
        title: station.name,
        subtitle: switch (station.record.instrumentalIntensity) {
          final value? => '計測震度 ${value.toStringAsFixed(1)}',
          null => station.record.intensityClass.historicalDescription,
        },
      ),
      EarthquakeHistoryJmaStationSelection(
        :final station,
        :final showingLpgmIntensity,
      ) =>
        (
          leading: <Widget>[
            if (station.intensity?.maxIntensity case final intensity?)
              JmaIntensityIcon(
                intensity: intensity,
                type: .filled,
                size: _iconSize,
              ),
            if (showingLpgmIntensity)
              if (station.intensity?.maxLpgmIntensity case final lpgm?)
                JmaLpgmIntensityIcon(
                  intensity: lpgm,
                  type: .filled,
                  size: _iconSize,
                ),
          ],
          title: station.station.name.ja,
          subtitle: showingLpgmIntensity
              ? switch (station.intensity?.sva) {
                  final sva? => '最大 ${sva.toStringAsFixed(1)} cm/s',
                  null => null,
                }
              : null,
        ),
      EarthquakeHistoryAreaSelection(
        :final name,
        :final maxIntensity,
        :final maxLpgmIntensity,
        :final maxShindoDbClass,
      ) =>
        (
          leading: <Widget>[
            if (maxShindoDbClass case final cls?)
              ShindoDbIntensityClassIcon(intensityClass: cls, size: _iconSize)
            else if (maxLpgmIntensity case final lpgm?)
              JmaLpgmIntensityIcon(
                intensity: lpgm,
                type: .filled,
                size: _iconSize,
              )
            else if (maxIntensity case final intensity?)
              JmaIntensityIcon(
                intensity: intensity,
                type: .filled,
                size: _iconSize,
              ),
          ],
          title: name,
          subtitle: switch ((
            maxShindoDbClass,
            maxLpgmIntensity,
            maxIntensity,
          )) {
            (final cls?, _, _) => '最大 ${cls.sectionTitle}',
            (null, final lpgm?, _) => '最大長周期地震動階級 ${lpgm.label}',
            (null, null, final intensity?) => '最大震度 ${intensity.label}',
            _ => '観測なし',
          },
        ),
    };

    return MapAnchoredTooltip(
      point: selection.point,
      leading: leading,
      title: title,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}
