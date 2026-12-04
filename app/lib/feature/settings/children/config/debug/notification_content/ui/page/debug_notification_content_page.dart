import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_kind.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/ui/action/debug_notification_content_action.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class const DebugNotificationContentPage({super.key})
    extends HookConsumerWidget {
  static const _defaultEventId = '20240101161010';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventIdController = useTextEditingController(text: _defaultEventId);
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
          const SizedBox(height: 16),
          TextField(
            controller: eventIdController,
            keyboardType: .number,
            decoration: const InputDecoration(
              labelText: 'eventId（14桁）',
              helperText: '過去の地震のIDを指定します',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            switch (kind.value) {
              .eew =>
                '${DebugNotificationContentAction.firstDelay.inSeconds}秒後に最初の通知、'
                    'その後${DebugNotificationContentAction.interval.inSeconds}秒ごとに続報を届けます'
                    '（計${kind.value.stepCount}件）。最初の通知を長押しして展開したままにすると、'
                    '続報のたびに第1報から最終報へ表示が進みます。',
              .earthquake =>
                '${DebugNotificationContentAction.firstDelay.inSeconds}秒後に通知を1件届けます。'
                    '長押しすると震度分布図を表示します。',
            },
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'アプリを開いたままだと通知が出ない場合があります。予約後にホーム画面へ戻ってください。',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: isBusy.value
                ? null
                : () async => run(
                    () async => action.schedule(
                      ref: ref,
                      context: context,
                      kind: kind.value,
                      eventId: eventIdController.text,
                    ),
                  ),
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('通知を予約'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: isBusy.value
                ? null
                : () async => run(
                    () async => action.cancel(ref: ref, context: context),
                  ),
            child: const Text('予約を取り消す'),
          ),
        ],
      ),
    );
  }
}
