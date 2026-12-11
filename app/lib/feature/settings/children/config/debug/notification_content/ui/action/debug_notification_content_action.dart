import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/data_source/notification_content_debug_data_source.dart';
import 'package:dio/dio.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_kind.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/repository/debug_notification_content_repository.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_notification_content_action.g.dart';

@Riverpod(keepAlive: true)
DebugNotificationContentAction debugNotificationContentAction(Ref ref) =>
    const DebugNotificationContentAction();

class const DebugNotificationContentAction() {
  static const firstDelay = Duration(seconds: 5);
  static const interval = Duration(seconds: 8);
  static final _eventIdPattern = RegExp(r'^\d{14}$');

  Future<void> schedule({
    required WidgetRef ref,
    required BuildContext context,
    required DebugNotificationContentKind kind,
    required String eventId,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    final trimmed = eventId.trim();
    if (!_eventIdPattern.hasMatch(trimmed)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('eventId は14桁の数字で入力してください')),
      );
      return;
    }
    try {
      final repository = await ref.read(
        debugNotificationContentRepositoryProvider.future,
      );
      await repository.schedule(
        kind: kind,
        eventId: trimmed,
        firstDelay: firstDelay,
        interval: interval,
      );
      messenger.showSnackBar(
        SnackBar(content: Text('${firstDelay.inSeconds}秒後に通知を送信します。')),
      );
    } on DioException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('地震の情報を取得できませんでした: ${e.message}')),
      );
    } on NotificationContentDebugException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('予約に失敗しました: ${e.message}')),
      );
    }
  }

  Future<void> cancel({
    required WidgetRef ref,
    required BuildContext context,
  }) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repository = await ref.read(
        debugNotificationContentRepositoryProvider.future,
      );
      final count = await repository.cancel();
      messenger.showSnackBar(
        SnackBar(content: Text('予約中の通知を$count件取り消しました')),
      );
    } on NotificationContentDebugException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('取り消しに失敗しました: ${e.message}')),
      );
    }
  }
}
