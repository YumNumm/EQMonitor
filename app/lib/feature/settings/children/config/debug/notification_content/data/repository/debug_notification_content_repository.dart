import 'package:collection/collection.dart';
import 'package:eqmonitor/core/api/api_client_provider.dart';
import 'package:eqmonitor/feature/earthquake_history/data/repository/earthquake_history_repository.dart';
import 'package:eqmonitor/feature/eew/data/converter/eew_api_converter.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/data_source/notification_content_debug_data_source.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/logic/debug_notification_content_message_builder.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_kind.dart';
import 'package:eqmonitor/feature/settings/children/config/debug/notification_content/data/model/debug_notification_content_message.dart';
import 'package:eqmonitor_api/eqmonitor_api.dart' as api;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_notification_content_repository.g.dart';

@riverpod
Future<DebugNotificationContentRepository> debugNotificationContentRepository(
  Ref ref,
) async {
  // await の後では ref.watch できないため、先にすべて購読する。
  final apiClient = ref.watch(apiClientProvider.future);
  final earthquakes = ref.watch(earthquakeHistoryRepositoryProvider.future);
  final dataSource = ref.watch(notificationContentDebugDataSourceProvider);
  final builder = ref.watch(debugNotificationContentMessageBuilderProvider);
  return DebugNotificationContentRepository(
    apiClient: await apiClient,
    earthquakes: await earthquakes,
    dataSource: dataSource,
    builder: builder,
  );
}

class const DebugNotificationContentRepository({
  required final api.ApiClient apiClient,
  required final EarthquakeHistoryRepository earthquakes,
  required final NotificationContentDebugDataSource dataSource,
  required final DebugNotificationContentMessageBuilder builder,
}) {
  Future<void> schedule({
    required DebugNotificationContentKind kind,
    required String eventId,
    required Duration firstDelay,
    required Duration interval,
  }) async {
    final message = await _message(kind: kind, eventId: eventId);
    await dataSource.schedule(
      kind: kind,
      eventId: eventId,
      title: message.title,
      body: message.body,
      firstDelay: firstDelay,
      interval: interval,
    );
  }

  Future<int> cancel() => dataSource.cancel();

  Future<DebugNotificationContentMessage> _message({
    required DebugNotificationContentKind kind,
    required String eventId,
  }) async {
    switch (kind) {
      case .eew:
        final response = await apiClient.eew.getV2EewEventId(eventId: eventId);
        final first = response.data.items
            .map((item) => item.toEewTelegramItem)
            .sorted((a, b) => a.compareReportOrder(b))
            .firstOrNull;
        if (first == null) {
          throw const NotificationContentDebugException(
            'この地震の緊急地震速報は見つかりませんでした',
          );
        }
        return builder.eew(first);
      case .earthquake:
        return builder.earthquake(
          await earthquakes.fetchEarthquakeDetail(eventId: eventId),
        );
    }
  }
}
