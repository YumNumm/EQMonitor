import 'package:eqmonitor/feature/eew/data/model/eew_telegram_item.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'eew_display_index_assigner.g.dart';

@riverpod
EewDisplayIndexAssigner eewDisplayIndexAssigner(Ref ref) =>
    const EewDisplayIndexAssigner();

class const EewDisplayIndexAssigner() {
  Map<String, int> assign({
    required Map<String, int> previous,
    required List<EewTelegramItem> eews,
  }) {
    if (eews.length < 2) {
      return const {};
    }
    final aliveEventIds = {for (final eew in eews) eew.eventId};
    final kept = {
      for (final MapEntry(:key, :value) in previous.entries)
        if (aliveEventIds.contains(key)) key: value,
    };
    final newcomers = [
      for (final eew in eews)
        if (!kept.containsKey(eew.eventId)) eew,
    ]..sort(compareOccurrence);
    final firstNewIndex =
        kept.values.fold(0, (max, v) => v > max ? v : max) + 1;
    return {
      ...kept,
      for (final (offset, eew) in newcomers.indexed)
        eew.eventId: firstNewIndex + offset,
    };
  }

  int compareOccurrence(EewTelegramItem left, EewTelegramItem right) {
    final leftTime = left.originTime ?? left.arrivalTime;
    final rightTime = right.originTime ?? right.arrivalTime;
    return switch ((leftTime, rightTime)) {
      (final l?, final r?) when l != r => l.compareTo(r),
      (null, _?) => 1,
      (_?, null) => -1,
      _ => left.eventId.compareTo(right.eventId),
    };
  }
}
