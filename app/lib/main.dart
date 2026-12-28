// ignore_for_file: prefer_void_to_null

import 'dart:async';
import 'dart:developer';
import 'dart:io';

import 'package:background_location_tracker/background_location_tracker.dart';
import 'package:background_downloader/background_downloader.dart';
import 'package:core/core.dart' as core;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:eqmonitor/app.dart';
import 'package:eqmonitor/core/component/error/error_card.dart';
import 'package:eqmonitor/core/component/error/fatal_error_screen.dart';
import 'package:eqmonitor/core/data/preferences/shared/shared_preferences.dart'
    as data_prefs;
import 'package:eqmonitor/core/model/environment.dart';
import 'package:eqmonitor/core/provider/app_group_settings_writer.dart';
import 'package:eqmonitor/core/provider/app_links_interaction.dart';
import 'package:eqmonitor/core/provider/application_documents_directory.dart';
import 'package:eqmonitor/core/provider/custom_provider_observer.dart';
import 'package:eqmonitor/core/provider/device_info.dart';
import 'package:eqmonitor/core/provider/environment/environment.dart';
import 'package:eqmonitor/core/provider/firebase/firebase_messaging_foreground.dart';
import 'package:eqmonitor/core/provider/firebase/firebase_messaging_interaction.dart';
import 'package:eqmonitor/core/provider/log/talker.dart';
import 'package:eqmonitor/core/provider/package_info.dart';
import 'package:eqmonitor/core/provider/shared_preferences.dart';
import 'package:eqmonitor/core/provider/travel_time/provider/travel_time_provider.dart';
import 'package:eqmonitor/core/realtime/data_source/eqmonitor/eqmonitor_ws_status_notifier.dart';
import 'package:eqmonitor/core/realtime/realtime_event_provider.dart';
import 'package:eqmonitor/core/startup/non_essential_startup_step.dart';
import 'package:eqmonitor/core/startup/startup_profiler.dart';
import 'package:eqmonitor/core/startup/startup_profiler_provider.dart';
import 'package:eqmonitor/core/theme/build_theme.dart';
import 'package:eqmonitor/core/theme/model/app_theme.dart';
import 'package:eqmonitor/core/util/guarded_unawaited.dart';
import 'package:eqmonitor/core/util/license/init_licenses.dart';
import 'package:eqmonitor/feature/devices/data/provider/push_token_sync_wiring.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/data/data_source/kyoshin_color_map_data_source.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/data/provider/kyoshin_color_map.dart';
import 'package:eqmonitor/feature/location/data/background_location_service.dart';
import 'package:eqmonitor/feature/location/data/headless/headless_location_callback.dart';
import 'package:eqmonitor/feature/map/data/notifier/map_configuration_notifier.dart';
import 'package:eqmonitor/feature/parameter/data/notifier/parameter_set_notifier.dart';
import 'package:eqmonitor/feature/telemetry/data/noop_telemetry.dart';
import 'package:eqmonitor/feature/telemetry/data/provider/app_launch_watcher_provider.dart';
import 'package:eqmonitor/feature/telemetry/data/provider/telemetry_database_provider.dart';
import 'package:eqmonitor/feature/telemetry/data/provider/telemetry_recorder_provider.dart';
import 'package:eqmonitor/feature/telemetry/data/provider/telemetry_uploader_provider.dart';
import 'package:eqmonitor/firebase_options.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart'
    hide SharedPreferencesAsync;
import 'package:talker_flutter/talker_flutter.dart';
import 'package:telemetry_store/telemetry_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await AppBootstrap.run();
  } on Object catch (error, stackTrace) {
    unawaited(() async {
      if (kIsWeb || Firebase.apps.isEmpty) {
        return;
      }
      try {
        await FirebaseCrashlytics.instance.recordError(
          error,
          stackTrace,
          fatal: true,
        );
      } on Object {
        talker.error(error, stackTrace);
      }
    }());
    // ErrorCard は context.designSystem を参照するため、アプリ本体と同じ
    // 既定テーマ (DesignSystemThemeExtension を含む) を渡す。
    final defaultTheme = AppTheme.eqmonitorDefault();
    runApp(
      ProviderScope(
        child: MaterialApp(
          theme: AppThemeDataBuilder.build(
            colorSet: defaultTheme.colorSetFor(.light),
            brightness: .light,
          ),
          darkTheme: AppThemeDataBuilder.build(
            colorSet: defaultTheme.colorSetFor(.dark),
            brightness: .dark,
          ),
          home: Scaffold(
            body: Center(
              child: ErrorCard(
                error: error,
                // ブートストラップ失敗時のフォールバックでは Provider が未 override のため
                // 詳細/問い合わせを押すと未実装 Provider で二次クラッシュする。抑制する。
                showDetails: false,
                showContact: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// アプリの起動シーケンス本体。各エントリポイントの `main()` から一度だけ呼ばれる。
class const AppBootstrap._() {
  static Future<ProviderContainer> run() async {
    final profiler = StartupProfiler();
    final buildConfig = BuildConfig.fromEnvironment();
    final isTelemetryEnabled = !kIsWeb && !buildConfig.isProduction;

    await SystemChrome.setEnabledSystemUIMode(
      .edgeToEdge,
      overlays: [.top],
    );

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: true,
      ),
    );

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    profiler.mark('firebase_init');

    talker = TalkerFlutter.init(
      settings: TalkerSettings(
        // ignore: avoid_redundant_argument_values
        useConsoleLogs: kDebugMode,
      ),
      logger: TalkerLogger(formatter: const ColoredLoggerFormatter()),
    );
    const isCrashlyticsEnabled = !kIsWeb && !kDebugMode;
    if (isCrashlyticsEnabled) {
      talker.configure(observer: CrashlyticsTalkerObserver());
    }

    FlutterError.onError = (error) {
      final exception = error.exception;
      talker.handle(exception, error.stack, 'Uncaught fatal exception');
      if (exception is ParallelWaitError) {
        talker.log(exception.errors.toString());
        final stackTrace = error.stack;
        if (stackTrace != null) {
          talker.log(stackTrace.toString());
        }
      }
      // silent はフレームワークが想定内として扱うエラー (画像の取得失敗など)。
      if (isCrashlyticsEnabled && !error.silent) {
        GuardedUnawaitedUtil.run(
          () => FirebaseCrashlytics.instance.recordFlutterError(error),
          onError: (recordError, stack) => talker.error(recordError, stack),
        );
      }
    };
    if (!kDebugMode) {
      ErrorWidget.builder = FatalErrorWidgetBuilder.build;
    }
    PlatformDispatcher.instance.onError = (exception, stackTrace) {
      talker.handle(exception, stackTrace, 'Uncaught async exception');
      log(
        'Uncaught async exception: ${exception.runtimeType} $exception',
        name: 'main',
      );
      if (exception is ParallelWaitError) {
        talker
          ..log(exception.errors.toString())
          ..log(exception.stackTrace.toString());
      }
      if (isCrashlyticsEnabled) {
        GuardedUnawaitedUtil.run(
          () => FirebaseCrashlytics.instance.recordError(
            exception,
            stackTrace,
            fatal: true,
          ),
          onError: (recordError, stack) => talker.error(recordError, stack),
        );
      }
      return true;
    };

    final nonEssentialStep = NonEssentialStartupStep(
      onError: (name, error, stackTrace) => talker.error(
        'Non-essential startup step failed: $name',
        error,
        stackTrace,
      ),
    );

    final deviceInfo = DeviceInfoPlugin();

    final (platformValues, (colorMap, telemetryDbPath, _), _) = await (
      (
        SharedPreferences.getInstance(),
        PackageInfo.fromPlatform(),
        (!kIsWeb && Platform.isAndroid
            ? deviceInfo.androidInfo
            : Future<Null>.value()),
        (!kIsWeb && Platform.isIOS ? deviceInfo.iosInfo : Future<Null>.value()),
        kIsWeb ? Future<Null>.value() : getApplicationDocumentsDirectory(),
      ).wait,
      (
        kIsWeb
            ? Future<Null>.value()
            : nonEssentialStep.run(
                name: 'kyoshin_color_map_load',
                action: const KyoshinColorMapDataSource().load,
              ),
        // テレメトリは必須機能ではないため、DB パス (iOS は App Group コンテナ) を
        // 解決できない場合は記録・送信を無効化して起動を継続する。
        isTelemetryEnabled
            ? nonEssentialStep.run(
                name: 'telemetry_db_path_resolve',
                action: TelemetryDbPathResolver.resolve,
              )
            : Future<Null>.value(),
        core.initializeTimeZones(),
      ).wait,
      // 以降の Provider 起動 (監視開始・API リクエスト) より前に完了している必要があるため、
      // 失敗は許容するが await は外さない。
      (
        !kIsWeb && (Platform.isAndroid || Platform.isIOS)
            ? nonEssentialStep.run(
                name: 'background_location_tracker_initialize',
                action: () => BackgroundLocationTracker.initialize(
                  callbackDispatcher: backgroundLocationCallbackDispatcher,
                ),
              )
            : Future<void>.value(),
        nonEssentialStep.run(
          name: 'firebase_app_check_activate',
          action: () => FirebaseAppCheck.instance.activate(
            providerAndroid: kDebugMode
                ? const AndroidDebugProvider()
                : const AndroidPlayIntegrityProvider(),
            providerApple: kDebugMode
                ? const AppleDebugProvider()
                : const AppleAppAttestProvider(),
          ),
        ),
      ).wait,
    ).wait;
    profiler.mark('parallel_init');
    LicenseInitializer.init();

    final isTelemetryDisabled = !isTelemetryEnabled || telemetryDbPath == null;

    if (!kIsWeb) {
      unawaited(
        FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
          !kDebugMode,
        ),
      );
    }

    final container = ProviderContainer(
      overrides: [
        buildConfigProvider.overrideWithValue(buildConfig),
        data_prefs.sharedPreferencesProvider.overrideWithValue(
          AsyncValue.data(platformValues.$1),
        ),
        sharedPreferencesProvider.overrideWithValue(
          SharedPreferencesAsync(platformValues.$1),
        ),
        packageInfoProvider.overrideWithValue(platformValues.$2),
        if (platformValues.$3 case final androidInfo?)
          androidDeviceInfoProvider.overrideWithValue(androidInfo),
        if (platformValues.$4 case final iosInfo?)
          iosDeviceInfoProvider.overrideWithValue(iosInfo),
        if (platformValues.$5 case final appDir?)
          applicationDocumentsDirectoryProvider.overrideWithValue(appDir),
        if (colorMap != null)
          kyoshinColorMapProvider.overrideWithValue(colorMap),
        if (telemetryDbPath != null)
          telemetryDbPathProvider.overrideWithValue(telemetryDbPath),
        if (isTelemetryDisabled) ...[
          telemetryRecorderProvider.overrideWithValue(
            const NoopTelemetryRecorder(),
          ),
          telemetryUploaderProvider.overrideWithValue(
            const NoopTelemetryUploader(),
          ),
        ],
        startupProfilerProvider.overrideWithValue(profiler),
      ],
      observers: [if (kDebugMode) CustomProviderObserver(talker)],
      retry: (_, _) => null,
    );

    // Splash とルーティングを待たずに、地図の Asset Pack 検証と style 生成を始める。
    // 失敗は Provider に残り、HomeMapView が表示する。
    GuardedUnawaitedUtil.run(() async {
      await container.read(mapConfigurationProvider.future);
      profiler.markOnce('map_style_ready');
    }, onError: (error, stack) => talker.error(error, stack));

    container.read(eqMonitorWsStatusProvider);
    container.read(realtimeEventsProvider);
    container.listen(backgroundLocationServiceProvider, (_, _) {});
    container.listen(firebaseMessagingInteractionProvider, (_, _) {});
    container.listen(firebaseMessagingForegroundProvider, (_, _) {});
    container.listen(appLinksInteractionProvider, (_, _) {});
    container.listen(pushTokenSyncStartupProvider, (_, _) {});
    if (isTelemetryEnabled && !isTelemetryDisabled) {
      unawaited(() async {
        try {
          final uploader = container.read(telemetryUploaderProvider);
          await uploader.flush();
        } on Exception catch (exception, stackTrace) {
          talker.error(exception, stackTrace);
        }
      }());
      container.read(appLaunchWatcherProvider);
    }

    profiler.mark('before_run_app');
    runApp(UncontrolledProviderScope(container: container, child: const App()));

    // ダウンローダー・通知プラグインは override 値を生まないため runApp 後に遅延初期化する。
    // 例外が発生しても起動フローを止めず talker に記録する。
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      GuardedUnawaitedUtil.run(
        () => FileDownloader().start(autoCleanDatabase: true),
        onError: (error, stack) => talker.error(error, stack),
      );
    }
    if (!kIsWeb) {
      GuardedUnawaitedUtil.run(() async {
        await container.read(localNotificationRepositoryProvider).initialize();
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
              alert: true,
              sound: true,
              badge: true,
            );
      }, onError: (error, stack) => talker.error(error, stack));
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      profiler.mark('home_first_frame');
      if (isTelemetryEnabled && !isTelemetryDisabled) {
        // バックグラウンドで完了する travel_time_load / parameter_load が
        // timingsMicros に記録されてからテレメトリを送信する。
        // 各ロードの失敗は計測の欠落として許容し、record() の失敗は talker に委ねる。
        Future<void> awaitQuietly(Future<Object?> f) async {
          try {
            await f;
          } catch (_) {}
        }

        GuardedUnawaitedUtil.run(() async {
          await awaitQuietly(container.read(travelTimeInternalProvider.future));
          await awaitQuietly(container.read(parameterSetProvider.future));
          final recorder = container.read(telemetryRecorderProvider);
          await recorder.record(
            TelemetryEvent.startupTiming(phasesMicros: profiler.timingsMicros),
          );
        }, onError: (error, stack) => talker.error(error, stack));
      }
    });

    if (!kIsWeb && Platform.isIOS) {
      container.listen(appGroupSettingsWriterProvider, (_, _) {});
    }
    return container;
  }
}
