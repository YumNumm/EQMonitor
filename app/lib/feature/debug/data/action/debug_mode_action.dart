import 'package:eqmonitor/core/provider/log/talker.dart';
import 'package:eqmonitor/core/router/router.dart';
import 'package:eqmonitor/feature/debug/data/provider/debug_menu_availability_provider.dart';
import 'package:eqmonitor/feature/debug/ui/dialog/debug_mode_warning_dialog.dart';
import 'package:eqmonitor/feature/devices/data/model/device_role.dart';
import 'package:eqmonitor/feature/devices/data/notifier/device_role_notifier.dart';
import 'package:eqmonitor/feature/settings/features/debug/debug_provider.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'debug_mode_action.g.dart';

@riverpod
DebugModeAction debugModeAction(Ref ref) => const DebugModeAction();

class const DebugModeAction() {
  static const requiredTapCount = 10;

  Future<void> requestEnable(WidgetRef ref, BuildContext context) async {
    if (ref.read(isDebugMenuAvailableProvider)) {
      return;
    }
    try {
      await DeviceRoleNotifier.refreshMutation.run(
        ref,
        (tsx) => tsx.get(deviceRoleProvider.notifier).refresh(),
      );
    } on Object catch (error, stackTrace) {
      talker.warning('[DeviceRole] refresh failed', error, stackTrace);
      return;
    }
    if (!context.mounted ||
        ref.read(deviceRoleProvider).value != DeviceRole.admin ||
        (ref.read(debugProvider).value ?? false)) {
      return;
    }
    final isAgreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const DebugModeWarningDialog(),
    );
    if (isAgreed != true) {
      return;
    }
    await ref.read(debugProvider.notifier).save(isEnabled: true);
  }

  Future<void> disable(WidgetRef ref, BuildContext context) async {
    await ref.read(debugProvider.notifier).save(isEnabled: false);
    if (!context.mounted) {
      return;
    }
    const SettingsRoute().go(context);
  }
}
