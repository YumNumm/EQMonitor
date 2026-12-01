import 'package:eqmonitor/feature/devices/data/model/device_role.dart';
import 'package:eqmonitor/feature/devices/data/notifier/device_role_notifier.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/logic/replay_waveform_station_calculator.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/model/replay_source.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/model/replay_waveform_station.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/notifier/replay_notifier.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'replay_waveform_stations_provider.g.dart';

@Riverpod(keepAlive: true)
Future<List<ReplayWaveformStation>> replayWaveformStations(Ref ref) async {
  final source = ref.watch(replayProvider.select((state) => state?.source));
  if (source is! ReplayEqrpSource) {
    return const [];
  }
  // リアルタイム震度の計算は特許第5946067号の式を含むため、Admin の端末に限る。
  final role = await ref.watch(deviceRoleProvider.future);
  return ref
      .watch(replayWaveformStationCalculatorProvider)
      .calculate(
        source.file.data,
        includeIntensities: role == DeviceRole.admin,
      );
}
