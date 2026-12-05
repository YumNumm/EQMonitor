import 'package:eqmonitor/core/util/date_time_format.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_history_parameter.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_notifier.dart';
import 'package:eqmonitor/feature/eew/data/eew_alive_telegram.dart';
import 'package:eqmonitor/feature/eew/data/model/eew_telegram_item.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_kind.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_preset.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/ui/action/debug_notification_content_action.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:m3e_core/m3e_core.dart';
import 'package:material_ui/material_ui.dart';

class const DebugNotificationContentPage({super.key})
    extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventIdController = useTextEditingController();
    final kind = useState(DebugNotificationContentKind.eew);
    final isBusy = useState(false);
    final action = ref.watch(debugNotificationContentActionProvider);
    final textTheme = Theme.of(context).textTheme;

    Future<void> run(Future<void> Function() task) async {
      if (isBusy.value) {
        return;
      }
      isBusy.value = true;
      try {
        await task();
      } finally {
        isBusy.value = false;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('通知の展開表示テスト')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<DebugNotificationContentKind>(
            segments: [
              for (final value in DebugNotificationContentKind.values)
                ButtonSegment(value: value, label: Text(value.label)),
            ],
            selected: {kind.value},
            onSelectionChanged: (selection) => kind.value = selection.first,
          ),
          const SizedBox(height: 24),
          Text('プリセット', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final preset in DebugNotificationContentPreset.values)
                ActionChip(
                  label: Text(preset.label),
                  onPressed: () => eventIdController.text = preset.eventId,
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text('実データから読み込み', style: textTheme.titleSmall),
          const SizedBox(height: 8),
          switch (kind.value) {
            .eew => _AliveEewSection(
              onSelected: (eventId) => eventIdController.text = eventId,
            ),
            .earthquake => const SizedBox.shrink(),
          },
          _RecentEarthquakeSection(
            onSelected: (eventId) => eventIdController.text = eventId,
          ),
          const SizedBox(height: 24),
          TextField(
            controller: eventIdController,
            keyboardType: .number,
            decoration: const InputDecoration(
              labelText: 'eventId（14桁）',
              helperText: 'プリセットか実データを選ぶと自動入力されます',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              M3EFilledButton.icon(
                icon: const Icon(Icons.play_arrow),
                label: const Text('開始'),
                onPressed: isBusy.value
                    ? null
                    : () => run(
                        () async => action.schedule(
                          ref: ref,
                          context: context,
                          kind: kind.value,
                          eventId: eventIdController.text,
                        ),
                      ),
              ),
              M3EOutlinedButton.icon(
                icon: const Icon(Icons.stop),
                label: const Text('終了'),
                onPressed: isBusy.value
                    ? null
                    : () => run(
                        () async => action.cancel(ref: ref, context: context),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            switch (kind.value) {
              .eew =>
                '開始から${DebugNotificationContentAction.firstDelay.inSeconds}秒後に通知を1件届けます。'
                    '長押しして展開したままにすると、${DebugNotificationContentAction.interval.inSeconds}秒ごとに'
                    '第1報から最終報へ${kind.value.stepCount}段階で表示が進みます。'
                    '緊急地震速報が発表されていない地震では、通知の文面だけを表示します。',
              .earthquake =>
                '開始から${DebugNotificationContentAction.firstDelay.inSeconds}秒後に通知を1件届けます。'
                    '長押しすると震度分布図を表示します。',
            },
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'アプリを開いたままだと通知が出ない場合があります。開始後にホーム画面へ戻ってください。'
            '終了は、まだ届いていない通知を取り消します。',
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class const _AliveEewSection({required final ValueChanged<String> onSelected})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eews =
        ref.watch(eewAliveTelegramProvider) ?? const <EewTelegramItem>[];
    return Column(
      children: [
        for (final eew in eews)
          ListTile(
            dense: true,
            leading: const Icon(Icons.bolt),
            title: Text(
              '${eew.hypocenter?.name ?? eew.headline ?? '(不明)'} '
              '第${eew.serialNo}報',
            ),
            subtitle: Text('発表中の緊急地震速報 / ${eew.eventId}'),
            trailing: const Icon(Icons.download),
            onTap: () => onSelected(eew.eventId),
          ),
      ],
    );
  }
}

class const _RecentEarthquakeSection({
  required final ValueChanged<String> onSelected,
}) extends ConsumerWidget {
  static const _parameter = EarthquakeHistoryParameter.all(
    sortBy: .eventId,
    sortOrder: .desc,
  );
  static const _limit = 8;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(earthquakeHistoryProvider(_parameter));
    return switch (history) {
      AsyncData(:final value) when value.items.isNotEmpty => Column(
        children: [
          for (final item in value.items.take(_limit).map((e) => e.earthquake))
            ListTile(
              dense: true,
              title: Text(item.hypocenter?.name ?? '(震源不明)'),
              subtitle: Text(
                [
                  if (item.originTime case final originTime?)
                    originTime.formatWithTz(
                      DateTimeFormat.yearMonthDayHourMinute,
                    ),
                  item.eventId,
                ].join(' / '),
              ),
              trailing: const Icon(Icons.download),
              onTap: () => onSelected(item.eventId),
            ),
        ],
      ),
      AsyncData() => const Text('直近の地震はありません'),
      AsyncError() => const Text('地震の一覧を取得できませんでした'),
      _ => const Padding(
        padding: EdgeInsets.all(8),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}
