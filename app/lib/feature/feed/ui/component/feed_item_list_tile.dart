import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/gen/fonts.gen.dart';
import 'package:eqmonitor/core/util/date_time_format.dart';
import 'package:eqmonitor/feature/feed/data/model/feed_items.dart';
import 'package:extensions/extensions.dart';
import 'package:material_ui/material_ui.dart';

extension FeedItemUrgencyColor on FeedItem {
  Color? get urgencyColor {
    if (priority == .critical) {
      return Color(0xFFD32F2F);
    }
    if (isHighUrgency) {
      return Color(0xFFF57C00);
    }
    return null;
  }
}

class const FeedItemListTile({
  required final FeedItem item,
  final void Function()? onTap,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorTheme = context.designSystem.colorTheme;
    final urgencyColor = item.urgencyColor;
    final dateStr =
        '${item.publishedAt.formatWithTz(.yearMonthDayHourMinute)}頃発表';

    final isEarthquakeNotice = item.feedType == .earthquakeNotice;
    final preferredTitle = isEarthquakeNotice ? item.summary : item.title;
    final title = (preferredTitle ?? '').replaceAll('◆', '');
    final summary = isEarthquakeNotice
        ? item.title?.replaceAll('◆', '')
        : item.summary;

    // ListTile.tileColor は Ink 描画でスクロール領域の外にはみ出すため Material で塗る
    return Material(
      type: urgencyColor == null ? .transparency : .canvas,
      color: urgencyColor?.withValues(alpha: 0.4),
      child: ListTile(
        onTap: onTap,
        title: Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: .bold,
          ),
          maxLines: 1,
          overflow: .ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: .start,
          mainAxisSize: .min,
          children: [
            if (summary != null && summary.isNotEmpty)
              Text(
                summary.toHalfWidth,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorTheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: .ellipsis,
              ),
            Text(
              dateStr,
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: FontFamily.googleSansCode,
                fontFamilyFallback: const [FontFamily.notoSansJP],
                letterSpacing: -0.2,
                color: colorTheme.onSurfaceVariant,
              ),
            ),
            // Row(
            //   children: [
            //     FeedTypeBadge(data: item.data),
            //     const SizedBox(width: 8),
            //     Text(
            //       dateStr,
            //       style: theme.textTheme.labelSmall?.copyWith(
            //         fontFamily: FontFamily.googleSansCode,
            //         fontFamilyFallback: const [FontFamily.notoSansJP],
            //         letterSpacing: -0.2,
            //         color: colorTheme.onSurfaceVariant,
            //       ),
            //     ),
            //   ],
            // ),
          ],
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: colorTheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
