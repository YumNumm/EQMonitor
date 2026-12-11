import 'package:eqmonitor/feature/devices/data/model/device_role.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_menu_availability_resolver.g.dart';

@riverpod
DebugMenuAvailabilityResolver debugMenuAvailabilityResolver(Ref ref) =>
    const DebugMenuAvailabilityResolver();

class const DebugMenuAvailabilityResolver() {
  bool resolve({required bool isDebugEnabled, required DeviceRole? role}) =>
      isDebugEnabled && role == DeviceRole.admin;
}
