import 'package:eqmonitor/feature/debug/data/logic/debug_menu_availability_resolver.dart';
import 'package:eqmonitor/feature/devices/data/notifier/device_role_notifier.dart';
import 'package:eqmonitor/feature/settings/features/debug/debug_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_menu_availability_provider.g.dart';

@Riverpod(keepAlive: true)
bool isDebugMenuAvailable(Ref ref) => ref
    .watch(debugMenuAvailabilityResolverProvider)
    .resolve(
      isDebugEnabled: ref.watch(debugProvider).value ?? false,
      role: ref.watch(deviceRoleProvider).value,
    );
