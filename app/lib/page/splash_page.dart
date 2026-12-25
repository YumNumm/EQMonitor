import 'dart:async';

import 'package:eqmonitor/core/component/progress/accessible_progress_indicator.dart';
import 'package:eqmonitor/core/fcm/notification_deep_link.dart';
import 'package:eqmonitor/core/provider/app_links_interaction.dart';
import 'package:eqmonitor/core/provider/firebase/firebase_messaging_interaction.dart';
import 'package:eqmonitor/core/provider/kmoni_observation_points/provider/kyoshin_observation_points_provider.dart';
import 'package:eqmonitor/core/provider/travel_time/provider/travel_time_provider.dart';
import 'package:eqmonitor/core/router/router.dart';
import 'package:eqmonitor/feature/earthquake_history/data/notifier/earthquake_history_config_notifier.dart';
import 'package:eqmonitor/feature/onboarding/data/notifier/onboarding_notifier.dart';
import 'package:eqmonitor/feature/start/data/notifier/start_notifier.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

class const SplashPage({super.key}) extends HookConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // ensure cold-start getInitialLink runs even if main.dart listen is delayed
    ref.listen(appLinksInteractionProvider, (_, _) {});
    ref.listen(firebaseMessagingInteractionProvider, (_, _) {});
    useEffect(() {
      // 重い初期化はトリガーのみ行い、完了を待たずに Home へ遷移する。
      // keepAlive のためバックグラウンドでロードは継続し、各消費画面が
      // 個別にローディング/エラーを表示する。
      ref
        ..read(travelTimeInternalProvider.future).ignore()
        ..read(kyoshinMonitorInternalObservationPointsConvertedProvider.future)
            .ignore()
        ..read(earthquakeHistoryConfigProvider)
        ..read(startProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        // オンボーディングのゲーティング状態は
        // GoRouter の redirect が同期的に `.value` を参照するため、
        // 遷移前にここで解決しておく。これらは keepAlive なので一度
        // 解決すればキャッシュされ、redirect が正しい値を参照できる。
        // (解決前に遷移すると AsyncLoading -> false と誤判定され、
        //  完了済みでも再起動のたびにオンボーディングが再表示される)
        //
        // Widget / カスタムスキームの cold start では getInitialLink が
        // 非同期のため、解決前に pending を読むと null のまま Home に留まる。
        await Future.wait([
          ref.read(onboardingCompletedProvider.future),
          ref.read(appLinksColdStartGateProvider).whenResolved,
          ref.read(pendingNotificationDeepLinkGateProvider).whenResolved,
        ]);
        if (!context.mounted) {
          return;
        }
        final pending =
            ref
                .read(pendingNotificationDeepLinkGateProvider)
                .consumePending() ??
            ref.read(appLinksColdStartGateProvider).consumePending();
        // onEnter 設定時は go の反映が非同期になり、直後の push が
        // /splash を土台にしてしまうため、反映を待ってから push する。
        final router = GoRouter.of(context);
        final routeApplied = Completer<void>();
        void onRouteApplied() {
          if (!routeApplied.isCompleted) {
            routeApplied.complete();
          }
        }

        router.routerDelegate.addListener(onRouteApplied);
        router.go(const HomeRoute().location);
        await routeApplied.future;
        router.routerDelegate.removeListener(onRouteApplied);
        switch (pending) {
          case NotificationRouteLink(location: '/'):
            break;
          case NotificationRouteLink(:final location):
            await router.push<void>(location);
          case NotificationUrlLink(:final uri):
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          case null:
            break;
        }
      });
      return null;
    }, const []);

    return const Scaffold(
      body: SafeArea(
        child: Center(child: AccessibleCircularProgressIndicator()),
      ),
    );
  }
}
