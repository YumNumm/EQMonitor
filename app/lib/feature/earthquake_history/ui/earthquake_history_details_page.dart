import 'package:eqmonitor/core/component/progress/accessible_progress_indicator.dart';
import 'package:eqmonitor/core/component/cached_data_banner.dart';
import 'package:eqmonitor/core/component/error/error_card.dart';
import 'package:eqmonitor/core/component/layout/history_detail_scope.dart';
import 'package:eqmonitor/core/component/scroll/bottom_bouncing_scroll_physics.dart';
import 'package:eqmonitor/core/component/sheet/basic_modal_sheet.dart';
import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/router/router.dart';
import 'package:eqmonitor/core/util/haptic.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_config_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_config_model.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/earthquake_history_details_display_resolver.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_data_source.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_telegram_comment_selector.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/intensity_display_mode.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_details_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/estimated_intensity_notice_notifier.dart';
import 'package:eqmonitor/feature/earthquake_history/data/provider/shindo_db_intensity_tree_provider.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/collapsible_segmented_control.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/current_location_intensity_card.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_history_details_map_view.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_hypocenter_information_card.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_history_map_legend.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/earthquake_intensity_card.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/modal/estimated_intensity_notice_dialog.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/nearby_earthquake_card.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_event_notes.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_hypocenter_information_card.dart';
import 'package:eqmonitor/feature/earthquake_replay/ui/components/earthquake_replay_button.dart';
import 'package:eqmonitor/feature/earthquake_replay/ui/components/replay_creation_entry_button.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:m3e_core/m3e_core.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistoryDetailsPage({
  required final String eventId,
  final VoidCallback? onClose,
  super.key,
}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailsState = ref.watch(earthquakeHistoryDetailsProvider(eventId));
    final showBackButton = HistoryDetailScope.showBackButtonOf(context);

    return switch (detailsState) {
      AsyncError(:final error) => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: showBackButton,
          leading: showBackButton && onClose != null
              ? BackButton(onPressed: onClose)
              : null,
        ),
        body: ErrorCard(
          error: error,
          onReload: () => HapticUtil.light(
            () => ref.refresh(earthquakeHistoryDetailsProvider(eventId)),
          ),
        ),
      ),
      AsyncValue(:final value?) => _LoadedContent(
        key: ValueKey(eventId),
        earthquake: value,
        onClose: onClose,
      ),
      _ => Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: showBackButton,
          leading: showBackButton && onClose != null
              ? BackButton(onPressed: onClose)
              : null,
        ),
        body: Center(
          child: Column(
            mainAxisSize: .min,
            children: [
              const AccessibleCircularProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                '各地の震度データを取得中...',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: .bold),
              ),
            ],
          ),
        ),
      ),
    };
  }
}

class const _LoadedContent({
  required final Earthquake earthquake,
  final VoidCallback? onClose,
  super.key,
}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasEstimated =
        earthquake.estimatedIntensityTileUrl != null ||
        earthquake.estimatedIntensityDemTileUrl != null;
    final hasLpgm = earthquake.intensity?.maxLpgmIntensity != null;

    final catalog = earthquake.catalog;
    final hasCatalog = catalog != null;
    final hasXml = earthquake.dataSources.contains(
      EarthquakeDataSource.jmaDisasterInformationXml,
    );
    final isDbOnly = hasCatalog && !hasXml;
    final showSourceToggle = hasCatalog && hasXml;

    const resolver = EarthquakeHistoryDetailsDisplayResolver();
    final source = useState(resolver.initialSource(hasCatalog: hasCatalog));
    final effectiveSource = resolver.effectiveSource(
      selected: source.value,
      hasCatalog: hasCatalog,
    );
    final showingDb =
        effectiveSource == EarthquakeDataSource.jmaIntensityDatabase;

    final displayMode = useState(
      hasEstimated ? IntensityDisplayMode.estimated : IntensityDisplayMode.jma,
    );
    final availableModes = resolver.availableModes(
      showingDb: showingDb,
      hasLpgm: hasLpgm,
      hasEstimated: hasEstimated,
    );
    final effectiveDisplayMode = resolver.effectiveMode(
      selected: displayMode.value,
      availableModes: availableModes,
    );

    final noticeShownAsync = ref.watch(estimatedIntensityNoticeShownProvider);
    final noticeShown = switch (noticeShownAsync) {
      AsyncData(:final value) => value,
      _ => null,
    };

    useEffect(() {
      if (hasEstimated && noticeShown == false) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) {
            return;
          }
          await EstimatedIntensityNoticeDialog.show(context);
          await ref
              .read(estimatedIntensityNoticeShownProvider.notifier)
              .markShown();
        });
      }
      return null;
    }, [hasEstimated, noticeShown]);

    final designSystem = context.designSystem;

    final telegramCommentLines = const EarthquakeTelegramCommentSelector()
        .selectLines(earthquake.telegramComments);

    return Scaffold(
      body: Stack(
        children: [
          EarthquakeHistoryDetailsMapView(
            earthquake: earthquake,
            displayMode: effectiveDisplayMode,
            showingDb: showingDb,
          ),
          SafeArea(
            bottom: false,
            child: BasicModalSheet(
              hasAppBar: false,
              expandToPane: onClose != null,
              initialPositionOverlay: EarthquakeHistoryMapLegend(
                intensity: showingDb ? null : earthquake.intensity,
                displayMode: effectiveDisplayMode,
                estimatedIntensityScalePalette:
                    earthquake.estimatedIntensityDemTileUrl == null
                    ? null
                    : ref.watch(
                        earthquakeHistoryConfigProvider.select(
                          (config) => switch (config.value?.details) {
                            EarthquakeHistoryDetailsConfig(
                              estimatedIntensityDemDisplayMode: .tenth,
                              :final estimatedIntensityDemPalette,
                            ) =>
                              estimatedIntensityDemPalette,
                            _ => null,
                          },
                        ),
                      ),
                shindoDbTree:
                    showingDb &&
                        effectiveDisplayMode == IntensityDisplayMode.jma
                    ? ref
                          .watch(
                            shindoDbIntensityTreeProvider(earthquake.eventId),
                          )
                          .value
                    : null,
              ),
              child: SingleChildScrollView(
                physics: const BottomBouncingScrollPhysics(),
                child: SafeArea(
                  child: Column(
                    children: [
                      if (showSourceToggle)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child:
                              CollapsibleSegmentedControl<EarthquakeDataSource>(
                                segments: const [
                                  SegmentItem(
                                    value: EarthquakeDataSource
                                        .jmaDisasterInformationXml,
                                    label: '防災情報 XML',
                                  ),
                                  SegmentItem(
                                    value: EarthquakeDataSource
                                        .jmaIntensityDatabase,
                                    label: '震度データベース',
                                  ),
                                ],
                                selected: effectiveSource,
                                onSelected: (v) => source.value = v,
                              ),
                        ),
                      CachedDataBanner(
                        values: [
                          ref.watch(
                            earthquakeHistoryDetailsProvider(
                              earthquake.eventId,
                            ),
                          ),
                        ],
                      ),
                      if (showingDb && catalog != null) ...[
                        ShindoDbHypocenterInformationCard(
                          catalog: catalog,
                          originTime: earthquake.originTime,
                        ),
                        ShindoDbEventNotes(catalog: catalog),
                      ] else
                        EarthquakeHypocenterInformationCard(item: earthquake),
                      CurrentLocationIntensityCard(item: earthquake),
                      EarthquakeIntensityCard(
                        item: earthquake,
                        displayMode: effectiveDisplayMode,
                        onDisplayModeChanged: (mode) =>
                            displayMode.value = mode,
                        availableModes: availableModes,
                        source: effectiveSource,
                        showDatabaseBadge: isDbOnly,
                      ),
                      ReplayCreationEntryButton(
                        originTime: earthquake.originTime,
                        label: earthquake.hypocenter?.name ?? '地震',
                        isExpanded: true,
                      ),
                      NearbyEarthquakeCard(earthquake: earthquake),
                      if (telegramCommentLines.isNotEmpty ||
                          earthquake.dataSources.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: SelectionArea(
                              child: Text.rich(
                                TextSpan(
                                  children: [
                                    for (final line in telegramCommentLines)
                                      TextSpan(text: '$line\n'),
                                    TextSpan(
                                      text:
                                          'データソース: ${earthquake.dataSources.map((e) => switch (e) {
                                            EarthquakeDataSource.jmaDisasterInformationXml => '気象庁防災情報 XML',
                                            EarthquakeDataSource.jmaIntensityDatabase => '気象庁震度データベース',
                                          }).join(', ')}',
                                    ),
                                  ],
                                ),
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: designSystem
                                          .colorTheme
                                          .onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      EarthquakeReplayButton(earthquake: earthquake),
                      if (hasXml)
                        _TelegramListButton(eventId: earthquake.eventId),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (HistoryDetailScope.showBackButtonOf(context) &&
              (onClose != null || Navigator.canPop(context)))
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: IconButton.filledTonal(
                  style: ButtonStyle(
                    shape: WidgetStatePropertyAll(
                      RoundedSuperellipseBorder(
                        side: BorderSide(
                          color: designSystem.colorTheme.primary.withValues(
                            alpha: 0.2,
                          ),
                        ),
                        borderRadius: BorderRadius.circular(128),
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onClose ?? () => context.pop(),
                  color: designSystem.colorTheme.primary,
                  padding: const EdgeInsets.all(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class const _TelegramListButton({required final String eventId})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final designSystem = context.designSystem;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: M3EFilledButton.tonalIcon(
        onPressed: () =>
            TelegramListByEventIdRoute(eventId: eventId).push<void>(context),
        icon: const Icon(Icons.list_alt),
        label: const Text('電文一覧を見る'),
        decoration: M3EButtonDecoration.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          backgroundColor: designSystem.colorTheme.secondaryContainer,
          foregroundColor: designSystem.colorTheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
