import 'package:eqmonitor/core/component/badge/hypocenter_index_badge.dart';
import 'package:eqmonitor/core/component/intenisty/jma_intensity_icon.dart';
import 'package:eqmonitor/core/component/intenisty/jma_lpgm_intensity_icon.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/earthquake_history_hypocenter_summary_builder.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_map_selection.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_type_icon.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_intensity_class_icon.dart';
import 'package:eqmonitor/feature/map/ui/map_anchored_tooltip.dart';
import 'package:eqmonitor/feature/parameter/data/logic/earthquake_parameter_location_resolver.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistorySelectionTooltip({
  required final EarthquakeHistoryMapSelection selection,
  required final Earthquake earthquake,
  required final bool showingDb,
  required final VoidCallback? onTap,
  super.key,
}) extends ConsumerWidget {
  static const _iconSize = 32.0;
  static const _locationResolver = EarthquakeParameterLocationResolver();
  static const _hypocenterSummary = EarthquakeHistoryHypocenterSummaryBuilder();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefectures =
        ref.watch(parameterSetProvider).value?.earthquake.prefectures ??
        const [];
    final (:leading, :title, :kana, :chips, :subtitle) = switch (selection) {
      EarthquakeHistoryShindoDbStationSelection(:final station) => (
        leading: <Widget>[
          ShindoDbIntensityClassIcon(
            intensityClass: station.record.intensityClass,
            size: _iconSize,
          ),
        ],
        title: station.name,
        kana: null,
        chips: const <String>[],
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
          kana: station.station.kana,
          chips: [station.station.owner],
          subtitle: switch (_locationResolver.stationLocation(
            prefectures: prefectures,
            stationCode: station.station.code,
          )) {
            (:final prefecture, :final city) => '$prefecture$city',
            null => null,
          },
        ),
      EarthquakeHistoryAreaSelection(
        :final code,
        :final isCity,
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
          kana: _locationResolver.areaKana(
            prefectures: prefectures,
            code: code,
            isCity: isCity,
          ),
          chips: const <String>[],
          subtitle:
              maxShindoDbClass == null &&
                  maxLpgmIntensity == null &&
                  maxIntensity == null
              ? '観測なし'
              : null,
        ),
      EarthquakeHistoryHypocenterSelection(:final index) =>
        switch (_hypocenterSummary.build(
          earthquake: earthquake,
          showingDb: showingDb,
          index: index,
        )) {
          (:final title, :final chips, :final subtitle) => (
            leading: <Widget>[
              if (index != null)
                HypocenterIndexBadge(index: '$index', size: _iconSize),
              if (!showingDb && earthquake.earthquakeType == .volcano)
                const EarthquakeTypeIcon(type: .volcano, size: _iconSize),
            ],
            title: title,
            kana: null,
            chips: chips,
            subtitle: subtitle,
          ),
          null => (
            leading: const <Widget>[],
            title: '震源',
            kana: null,
            chips: const <String>[],
            subtitle: null,
          ),
        },
    };

    return MapAnchoredTooltip(
      point: selection.point,
      leading: leading,
      title: title,
      kana: kana,
      chips: chips,
      subtitle: subtitle,
      onTap: onTap,
    );
  }
}
