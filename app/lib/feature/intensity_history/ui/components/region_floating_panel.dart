import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/extension/async_value.dart';
import 'package:eqmonitor/core/gen/fonts.gen.dart';
import 'package:eqmonitor/core/util/date_time_format.dart';
import 'package:eqmonitor/feature/intensity_history/data/notifier/city_max_intensity_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class const RegionFloatingPanel({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final aggregatedAt = ref
        .watch(cityMaxIntensityProvider)
        .valueOrPrevious
        ?.aggregatedAt;
    final typography = context.designSystem.typography;

    return Card(
      color: context.designSystem.colorTheme.surface.withValues(alpha: 0.9),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '市区町村別 ',
                    style: typography.bodySmall.copyWith(
                      fontWeight: .bold,
                    ),
                  ),
                  TextSpan(
                    text: '最大観測震度',
                    style: typography.titleSmall,
                  ),
                ],
              ),
            ),
            _RefreshedAtLabel(aggregatedAt: aggregatedAt),
          ],
        ),
      ),
    );
  }
}

class const _RefreshedAtLabel({
  required final DateTime? aggregatedAt,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final aggregatedAt = this.aggregatedAt;
    if (aggregatedAt == null) {
      return const SizedBox.shrink();
    }
    return Text(
      '${aggregatedAt.formatWithTz(.monthDayHourMinute)} 更新',
      maxLines: 1,
      overflow: .ellipsis,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: context.designSystem.colorTheme.onSurface.withValues(alpha: 0.7),
        fontFamily: FontFamily.googleSansCode,
      ),
    );
  }
}
