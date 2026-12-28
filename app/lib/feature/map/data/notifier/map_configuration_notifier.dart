import 'dart:convert';

import 'package:eqmonitor/core/data/preferences/shared/shared_preferences_data_source.dart';
import 'package:eqmonitor/core/data/preferences/shared/shared_preferences_key.dart';
import 'package:eqmonitor/core/theme/provider/app_theme_notifier.dart';
import 'package:eqmonitor/core/theme/theme_provider.dart';
import 'package:eqmonitor/feature/map/data/model/map_configuration.dart';
import 'package:eqmonitor/feature/map/data/provider/map_style_util.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'map_configuration_notifier.g.dart';

@Riverpod(keepAlive: true)
class MapConfigurationNotifier extends _$MapConfigurationNotifier {
  @override
  Future<MapConfiguration> build() async {
    // 保存済みテーマの読込前に既定色で style を作ると、直後の再生成で
    // MapLibreMap が作り直される。
    await ref.read(themeModeProvider.future);
    await ref.read(appThemeProvider.future);
    final brightness = ref.watch(effectiveBrightnessProvider);
    var savedState =
        await _load() ?? const MapConfiguration(theme: MapTheme.system);
    if (savedState.theme == MapTheme.system) {
      savedState = savedState.copyWith(
        theme: brightness == .dark ? MapTheme.dark : MapTheme.light,
      );
    }

    final colorSet = ref.watch(activeColorSetProvider);
    final util = ref.watch(mapStyleUtilProvider);
    final styleString = await util.getStyle(mapColors: colorSet.mapColors);

    return savedState.copyWith(styleString: styleString);
  }

  Future<MapConfiguration?> _load() async {
    final sharedPreferences = await ref.read(
      sharedPreferencesDataSourceProvider.future,
    );
    final json = await sharedPreferences.getString(
      key: SharedPreferencesKey.mapConfiguration,
    );
    if (json == null) {
      return null;
    }
    // 旧バージョンの保存値などを解釈できない場合に地図全体を表示不能にしないよう、
    // 既定値へ戻す。
    try {
      return MapConfiguration.fromJson(
        jsonDecode(json) as Map<String, dynamic>,
      );
    } on Object {
      return null;
    }
  }
}
