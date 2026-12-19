import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/util/date_time_format.dart';
import 'package:eqmonitor/feature/feed/data/model/feed_items.dart';
import 'package:extensions/extensions.dart';
import 'package:material_ui/material_ui.dart';

extension FeedItemDataDisplay on FeedItemData {
  String get text => switch (this) {
    FeedItemDataEarthquakeNotice(:final text) => text,
    FeedItemDataEarthquakeExplanation(:final text) => text,
    FeedItemDataEarthquakeCounts(:final text) => text ?? '',
    FeedItemDataEarthquakeNankai(:final text) => text ?? '',
    FeedItemDataAppUpdate(:final version) => 'バージョン ${version ?? ""}',
    FeedItemDataIncident() => '障害情報',
    FeedItemDataDeveloperMessage() => '開発者からのお知らせ',
  };

  String? get url => switch (this) {
    FeedItemDataAppUpdate(:final url) => url,
    FeedItemDataIncident(:final url) => url,
    FeedItemDataDeveloperMessage(:final url) => url,
    _ => null,
  };

  String get typeLabel => switch (this) {
    FeedItemDataEarthquakeNotice() => '地震情報',
    FeedItemDataEarthquakeExplanation() => '地震解説',
    FeedItemDataEarthquakeCounts() => '地震回数',
    FeedItemDataEarthquakeNankai(:final telegramType) => switch (telegramType) {
      .nankaiTroughExtra || .nankaiTroughExplanation => '南海トラフ',
      .hokkaidoSanrikuSubsequentAdvisory => '後発地震注意情報',
    },
    FeedItemDataAppUpdate() => 'アップデート',
    FeedItemDataIncident() => '障害情報',
    FeedItemDataDeveloperMessage() => 'お知らせ',
  };
}

class const FeedItemListTileContent({required final FeedItem item, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateStr = item.publishedAt.formatWithTz(.yearMonthDayHourMinute);

    final summaryFirstLine = item.summary?.split("\n").firstOrNull;
    final title = summaryFirstLine ?? item.title ?? "";

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              Text(
                title.replaceAll("◆", "").replaceAll("\n", "").toHalfWidth,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: .bold,
                  color: context.designSystem.colorTheme.onSurface,
                ),
                maxLines: 1,
                overflow: .ellipsis,
              ),
              Text(
                dateStr,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: context.designSystem.colorTheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: context.designSystem.colorTheme.onSurfaceVariant,
        ),
      ],
    );
  }
}

class const FeedTypeBadge({required final FeedItemData data, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Text(
      data.typeLabel,
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: context.designSystem.colorTheme.onSurfaceVariant),
    );
  }
}
