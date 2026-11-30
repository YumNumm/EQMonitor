import 'package:collection/collection.dart';
import 'package:eqmonitor/feature/eew/data/eew_alive_telegram.dart';
import 'package:eqmonitor/feature/eew/data/logic/eew_display_index_assigner.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'eew_display_index_notifier.g.dart';

@Riverpod(keepAlive: true)
class EewDisplayIndex extends _$EewDisplayIndex {
  @override
  Map<String, int> build() => ref
      .watch(eewDisplayIndexAssignerProvider)
      .assign(
        previous: stateOrNull ?? const {},
        eews: ref.watch(eewAliveTelegramProvider) ?? const [],
      );

  @override
  bool updateShouldNotify(Map<String, int> previous, Map<String, int> next) =>
      !const MapEquality<String, int>().equals(previous, next);
}
