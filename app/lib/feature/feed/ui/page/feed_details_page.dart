import 'package:eqmonitor/core/component/cached_data_banner.dart';
import 'package:eqmonitor/core/component/error/error_card.dart';
import 'package:eqmonitor/core/component/progress/accessible_progress_indicator.dart';
import 'package:eqmonitor/core/gen/fonts.gen.dart';
import 'package:eqmonitor/core/util/date_time_format.dart';
import 'package:eqmonitor/core/util/haptic.dart';
import 'package:eqmonitor/feature/feed/data/model/feed_items.dart';
import 'package:eqmonitor/feature/feed/data/provider/feed_by_source_provider.dart';
import 'package:eqmonitor/feature/feed/ui/component/feed_item_card.dart';
import 'package:extensions/extensions.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:m3e_core/m3e_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class const FeedDetailsPage({required final String telegramHash, super.key})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(feedBySourceProvider(telegramHash));

    return Scaffold(
      appBar: AppBar(title: const Text('お知らせ')),
      body: Column(
        children: [
          CachedDataBanner(
            values: [feed],
          ),
          Expanded(
            child: feed.when(
              skipError: true,
              loading: () =>
                  const Center(child: AccessibleCircularProgressIndicator()),
              error: (error, _) => ErrorCard(
                error: error,
                onReload: () => HapticUtil.light(
                  () => ref.invalidate(feedBySourceProvider(telegramHash)),
                ),
              ),
              data: (item) => FeedDetailsBody(item: item),
            ),
          ),
        ],
      ),
    );
  }
}

class const FeedDetailsBody({required final FeedDetail item, super.key})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateStr = item.publishedAt.formatWithTz(
      .yearMonthDayHourMinuteJapanese,
    );
    final rawUrl = item.data.url;
    final url = (rawUrl != null && rawUrl.isNotEmpty)
        ? Uri.tryParse(rawUrl)
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16) + MediaQuery.paddingOf(context),
      child: SelectionArea(
        child: Column(
          spacing: 8,
          crossAxisAlignment: .start,
          children: [
            if (item.title case final title?)
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: .bold,
                ),
              ),
            Row(
              mainAxisAlignment: .spaceBetween,
              crossAxisAlignment: .start,
              children: [
                FeedTypeBadge(data: item.data),
                const Spacer(),
                Flexible(
                  child: Text(
                    dateStr,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontFamily: FontFamily.googleSansCode,
                      fontFamilyFallback: const [FontFamily.notoSansJP],
                      letterSpacing: -0.2,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            Text(
              _removeContactInfo(
                _bodyText(item),
              ).toHalfWidth,
            ),
            if (url != null) ...[
              const SizedBox(height: 24),
              SelectionContainer.disabled(
                child: M3EFilledButton.icon(
                  onPressed: () async =>
                      launchUrl(url, mode: .externalApplication),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('詳細を開く'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _bodyText(FeedDetail item) {
    if (item.body case final body? when body.isNotEmpty) {
      return body;
    }
    return switch (item.data) {
      FeedItemDataEarthquakeNankai(:final text, :final earthquakeInfo) =>
        text ?? earthquakeInfo?.text ?? item.summary ?? '',
      final data => data.text,
    };
  }

  /// 本文末尾の問い合わせ先を削除する
  static String _removeContactInfo(String text) {
    // `本件問い合わせ先` よりも後ろの文字列を削除する
    final contactInfoIndex = text.indexOf('本件問い合わせ先');
    if (contactInfoIndex == -1) {
      return text;
    }
    return text.substring(0, contactInfoIndex);
  }
}
