import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_kind.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notification_content_debug_data_source.g.dart';

@Riverpod(keepAlive: true)
NotificationContentDebugDataSource notificationContentDebugDataSource(
  Ref ref,
) => const NotificationContentDebugDataSource();

class const NotificationContentDebugDataSource() {
  static const _channel = MethodChannel(
    'net.yumnumm.eqmonitor/notification_content_debug',
  );

  Future<int> schedule({
    required DebugNotificationContentKind kind,
    required String eventId,
    required String title,
    required String body,
    required Duration firstDelay,
    required Duration interval,
  }) async {
    final count = await _invoke<int>('schedule', <String, dynamic>{
      'kind': kind.wireName,
      'eventId': eventId,
      'title': title,
      'body': body,
      'stepCount': kind.stepCount,
      'firstDelaySeconds': firstDelay.inSeconds.toDouble(),
      'intervalSeconds': interval.inSeconds.toDouble(),
    });
    return count ?? 0;
  }

  Future<int> cancel() async => await _invoke<int>('cancel') ?? 0;

  Future<T?> _invoke<T>(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException catch (e) {
      throw NotificationContentDebugException(e.message ?? e.code);
    } on MissingPluginException catch (e) {
      throw NotificationContentDebugException(
        e.message ?? 'ネイティブ実装が見つかりません',
      );
    }
  }
}

class const NotificationContentDebugException(final String message)
    implements Exception {
  @override
  String toString() => 'NotificationContentDebugException: $message';
}
