import 'package:eqmonitor/feature/debug/data/logic/debug_menu_availability_resolver.dart';
import 'package:eqmonitor/feature/devices/data/model/device_role.dart';
import 'package:flutter_test/flutter_test.dart';

bool _resolve({required DeviceRole? role, required bool isDebugEnabled}) =>
    const DebugMenuAvailabilityResolver().resolve(
      isDebugEnabled: isDebugEnabled,
      role: role,
    );

void main() {
  group('DebugMenuAvailabilityResolver', () {
    test('デバッグモードONのAdminロールは開ける', () {
      expect(_resolve(role: DeviceRole.admin, isDebugEnabled: true), isTrue);
    });

    test('デバッグモードOFFならAdminロールでも開けない', () {
      expect(_resolve(role: DeviceRole.admin, isDebugEnabled: false), isFalse);
    });

    test('デバッグモードONでもAdmin以外は開けない', () {
      expect(_resolve(role: DeviceRole.user, isDebugEnabled: true), isFalse);
    });

    test('ロールを取得できない場合は開けない', () {
      expect(_resolve(role: null, isDebugEnabled: true), isFalse);
    });
  });
}
