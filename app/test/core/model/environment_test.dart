import 'package:eqmonitor/core/model/environment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BuildConfig defaults', () {
    test('isShakeDetectionEnabled は既定で true', () {
      const config = BuildConfig(
        restApiUrl: '',
        appIdSuffix: '',
        appName: 'EQMonitor',
        commitInformation: 'test',
        flavor: Flavor.dev,
        wsApiUrl: '',
        googleIosClientId: '',
        googleAndroidClientId: '',
        buildTimestamp: '',
        buildCommitMessage: '',
        revenueCatApiKeyIos: '',
        revenueCatApiKeyAndroid: '',
      );
      expect(config.isShakeDetectionEnabled, isTrue);
    });
  });
}
