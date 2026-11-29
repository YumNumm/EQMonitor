import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/gen/fonts.gen.dart';
import 'package:eqmonitor/core/provider/clock/app_clock.dart';
import 'package:eqmonitor/core/provider/clock/time_mode.dart';
import 'package:eqmonitor/core/provider/time_ticker.dart';
import 'package:eqmonitor/feature/eew/data/eew_alive_telegram.dart';
import 'package:eqmonitor/feature/eew/data/logic/eew_region_forecast_resolver.dart';
import 'package:eqmonitor/feature/home/ui/component/eew/eew_detection_method_badge.dart';
import 'package:eqmonitor/feature/map/ui/map_anchored_tooltip.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const EewRegionForecastTooltip({
  required final String regionCode,
  required final String regionName,
  required final Geographic point,
  super.key,
}) extends ConsumerWidget {
  static const _resolver = EewRegionForecastResolver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final forecast = _resolver.resolve(
      eews: ref.watch(eewAliveTelegramProvider) ?? const [],
      regionCode: regionCode,
    );
    if (forecast == null) {
      return const SizedBox.shrink();
    }
    final now = switch (ref.watch(appClockProvider)) {
      ReplayTimeMode(:final currentTime) => currentTime,
      _ => ref.watch(timeTickerProvider()).value,
    };
    final arrival = _resolver.arrivalText(forecast, now: now);
    final colorTheme = context.designSystem.colorTheme;
    final textTheme = Theme.of(context).textTheme;
    final detailStyle = textTheme.bodyMedium?.copyWith(
      fontWeight: .bold,
      fontFamily: FontFamily.notoSansJP,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return MapAnchoredTooltip(
      point: point,
      leading: const [],
      title: regionName,
      chips: [if (forecast.isWarning) '警報'],
      details: [
        Text(_resolver.intensityText(forecast), style: detailStyle),
        if (arrival != null || forecast.isPlum)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Row(
              mainAxisSize: .min,
              spacing: 6,
              children: [
                if (arrival case final text?)
                  Flexible(child: Text(text, style: detailStyle)),
                if (forecast.isPlum)
                  EewDetectionMethodBadge(
                    label: 'PLUM 法',
                    color: colorTheme.onSurface,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
