import 'dart:async';

import 'package:eqmonitor/core/component/progress/accessible_progress_indicator.dart';
import 'package:collection/collection.dart';
import 'package:eqmonitor/core/component/error/error_card.dart';
import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/provider/clock/app_clock.dart';
import 'package:eqmonitor/core/router/router.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/notifier/replay_control_panel_expanded_notifier.dart';
import 'package:eqmonitor/feature/earthquake_replay/data/notifier/replay_exit_notice_notifier.dart';
import 'package:eqmonitor/feature/earthquake_replay/ui/components/replay_status_card.dart';
import 'package:eqmonitor/feature/eew/data/eew_alive_telegram.dart';
import 'package:eqmonitor/feature/home/data/model/home_configuration_model.dart';
import 'package:eqmonitor/feature/home/data/notifier/home_configuration_notifier.dart';
import 'package:eqmonitor/feature/home/data/provider/map_camera_state_provider.dart';
import 'package:eqmonitor/feature/home/ui/component/debug/home_debug_hud.dart';
import 'package:eqmonitor/feature/home/ui/component/map/home_map_controller_card.dart';
import 'package:eqmonitor/feature/home/ui/component/map/home_map_options.dart';
import 'package:eqmonitor/feature/home/ui/component/map/kyoshin_monitor_station_tooltip.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/eew_estimated_intensity_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/eew_hypocenter_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/eew_ps_wave_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/eew_warning_regions_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/home_map_focus_bounds_debug_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/home_map_label_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/home_map_user_location_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/kyoshin_monitor_observation_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/layer/shake_detection_layer.dart';
import 'package:eqmonitor/feature/home/ui/component/map/modal/home_map_label_debug_modal.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/data/notifier/kyoshin_monitor_settings.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/ui/components/connection_status_card.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/ui/components/kyoshin_monitor_scale_card.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/ui/components/kyoshin_monitor_status_card.dart';
import 'package:eqmonitor/feature/map/data/model/map_configuration.dart';
import 'package:eqmonitor/feature/map/data/notifier/map_configuration_notifier.dart';
import 'package:eqmonitor/feature/map/ui/map_operation_queue_scope.dart';
import 'package:eqmonitor/feature/map/ui/maplibre_event_provider.dart';
import 'package:eqmonitor/feature/settings/features/debug/debug_provider.dart';
import 'package:eqmonitor/feature/shake_detection/data/provider/shake_detection_merge_provider.dart';
import 'package:eqmonitor/feature/eew/data/logic/eew_region_forecast_resolver.dart';
import 'package:eqmonitor/feature/home/data/model/home_map_selection.dart';
import 'package:eqmonitor/feature/home/ui/component/map/eew_region_forecast_tooltip.dart';
import 'package:eqmonitor/feature/home/ui/component/map/home_map_selection_scope.dart';
import 'package:eqmonitor/feature/location/data/nearest_jma_feature.dart';
import 'package:lat_lng/lat_lng.dart' as lat_lng;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

class const HomeMapView({super.key}) extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mapConfiguration = ref.watch(mapConfigurationProvider);
    final designSystem = context.designSystem;
    final colorTheme = designSystem.colorTheme;
    final spacing = designSystem.spacing;
    final typography = designSystem.typography;

    return switch (mapConfiguration) {
      AsyncData(value: MapConfiguration(:final styleString?)) => _MapContent(
        styleString: styleString,
      ),
      AsyncError(:final error) => Center(child: ErrorCard(error: error)),
      _ => Center(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.xl,
            vertical: spacing.lg,
          ),
          decoration: BoxDecoration(
            color: colorTheme.surfaceContainerHigh.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(designSystem.shape.card),
            border: Border.all(color: colorTheme.outlineVariant),
          ),
          child: Column(
            mainAxisSize: .min,
            children: [
              const AccessibleCircularProgressIndicator(),
              SizedBox(height: spacing.md),
              Text('地図を準備しています', style: typography.bodyMedium),
            ],
          ),
        ),
      ),
    };
  }
}

class const _MapContent({required final String styleString})
    extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeAsync = ref.watch(homeConfigurationProvider);
    final mapSettings = homeAsync.value?.map ?? const HomeMapSettings();
    final showLocation = homeAsync.value?.common.showLocation ?? false;

    final mapOptions = const HomeMapOptionsBuilder().build(
      context: context,
      styleString: styleString,
      map: mapSettings,
    );

    // テーマ/ダークモード変更で styleString が変わった場合も含め、
    // マップ設定が変わるたびに MapLibreMap を再生成する。
    final mapKey = Object.hash(
      styleString,
      mapSettings.maxZoom,
      mapSettings.lockBearing,
      mapSettings.defaultBounds,
      mapSettings.customBounds,
      showLocation,
    );

    return MapOperationQueueScope(
      child: MapLibreEventProvider(
        child: _MapLibreMapHost(
          key: ValueKey(mapKey),
          mapOptions: mapOptions,
          children: [
            Consumer(
              builder: (context, ref, _) {
                final fillMode = ref.watch(
                  homeConfigurationProvider.select(
                    (a) => a.value?.eew.fillMode ?? .intensity,
                  ),
                );
                final eews = ref.watch(eewAliveTelegramProvider) ?? [];
                final regions = eews
                    .map((eew) => eew.forecastIntensity?.regions)
                    .nonNulls
                    .flattened
                    .toList();
                return switch (fillMode) {
                  .intensity => EewEstimatedIntensityLayer(eewRegions: regions),
                  .warning => EewWarningRegionsLayer(eews: eews),
                  .none => const SizedBox.shrink(),
                };
              },
            ),
            const KyoshinMonitorObservationLayer(),
            Consumer(
              builder: (context, ref, _) {
                final eews = ref.watch(eewAliveTelegramProvider) ?? [];
                return EewPsWaveLayer(eews: eews);
              },
            ),
            Consumer(
              builder: (context, ref, _) => ShakeDetectionLayer(
                events: ref.watch(shakeDetectionVisibleProvider),
              ),
            ),
            Consumer(
              builder: (context, ref, _) => EewHypocenterLayer(
                eews: ref.watch(eewAliveTelegramProvider) ?? [],
                enableBlink: true,
              ),
            ),
            const HomeMapLabelLayer(),
            const HomeMapFocusBoundsDebugLayer(),
            if (showLocation) const HomeMapUserLocationLayer(),
          ],
          header: const SafeArea(child: _MapHeader()),
        ),
      ),
    );
  }
}

/// [MapLibreMap] 本体を保持する Widget。
///
/// [ValueKey] による remount（設定トグル・スタイル変更等）が発生すると
/// この Widget 自体が unmount→remount されるため、破棄時に
/// [HomeMapCameraState] が保持する [MapController] を確実にクリアできる。
class const _MapLibreMapHost({
  required final MapOptions mapOptions,
  required final List<Widget> children,
  required final Widget header,
  super.key,
}) extends HookConsumerWidget {
  static const _kmoniHitRadius = 8.0;
  static const _eewForecastResolver = EewRegionForecastResolver();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controllerRef = useRef<MapController?>(null);
    final selection = useState<HomeMapSelection?>(null);
    final cameraNotifier = ref.read(homeMapCameraStateProvider.notifier);

    // Hook の破棄コールバックは Element が unmount された後に呼ばれるため、
    // その時点で ref.read() を呼ぶと StateError になる。build 時点で取得した
    // notifier を closure で保持しておく。
    useEffect(
      () => () {
        final controller = controllerRef.value;
        if (controller != null) {
          cameraNotifier.clearController(controller: controller);
        }
      },
      [cameraNotifier],
    );

    return LayoutBuilder(
      builder: (context, constraints) => MapLibreMap(
        key: ValueKey(constraints.biggest),
        options: mapOptions,
        onMapCreated: (controller) async {
          if (!context.mounted) {
            return;
          }
          controllerRef.value = controller;
          await ref
              .read(homeMapCameraStateProvider.notifier)
              .setController(
                controller: controller,
                viewportSize: constraints.biggest,
              );
        },
        onClick: (event) async {
          final controller = controllerRef.value;
          if (controller == null) {
            return;
          }
          final next = await _resolveSelection(ref, controller, event);
          if (!context.mounted) {
            return;
          }
          selection.value = next != null && next != selection.value
              ? next
              : null;
        },
        onCameraMoveStart: (event) {
          MapLibreEventProvider.maybeOf(context)?.emit(event);
          if (event.reason == CameraChangeReason.gesture) {
            selection.value = null;
            ref
                .read(homeMapCameraStateProvider.notifier)
                .handleUserMapGesture();
            ref.read(replayControlPanelExpandedProvider.notifier).collapse();
          }
        },
        children: [
          ...children,
          switch (selection.value) {
            HomeMapKmoniStationSelection(:final name, :final point) =>
              KyoshinMonitorStationTooltip(
                key: const ValueKey('kmoni-station-tooltip'),
                name: name,
                point: point,
              ),
            HomeMapEewRegionSelection(:final code, :final name, :final point) =>
              EewRegionForecastTooltip(
                key: const ValueKey('eew-region-tooltip'),
                regionCode: code,
                regionName: name,
                point: point,
              ),
            null => const SizedBox.shrink(),
          },
          HomeMapSelectionScope(
            clearSelection: () => selection.value = null,
            child: header,
          ),
        ],
      ),
    );
  }

  Future<HomeMapSelection?> _resolveSelection(
    WidgetRef ref,
    MapController controller,
    MapEventClick event,
  ) async {
    if (await _findKmoniStation(controller, event.screenPoint) case (
      :final name,
      :final point,
    )) {
      return HomeMapKmoniStationSelection(name: name, point: point);
    }
    final eews = ref.read(eewAliveTelegramProvider) ?? const [];
    if (!_eewForecastResolver.hasForecast(eews)) {
      return null;
    }
    final region = await ref.read(
      jmaMapAreaForecastLocalEInsideProvider(
        lat_lng.LatLng(event.point.lat, event.point.lon),
      ).future,
    );
    final code = region?.property?.code;
    final name = region?.property?.name;
    if (code == null || name == null) {
      return null;
    }
    return _eewForecastResolver.resolve(eews: eews, regionCode: code) == null
        ? null
        : HomeMapEewRegionSelection(code: code, name: name, point: event.point);
  }

  Future<({String name, Geographic point})?> _findKmoniStation(
    MapController controller,
    Offset screenPoint,
  ) async {
    final hits = await controller.queryRenderedFeatures(
      .rect(Rect.fromCircle(center: screenPoint, radius: _kmoniHitRadius)),
      layerIds: const [
        KyoshinMonitorObservationLayer.layerId,
        KyoshinMonitorObservationLayer.iconLayerId,
      ],
    );
    final candidates = [
      for (final hit in hits)
        if ((hit.properties['name'], hit.geometry) case (
          final String name,
          Point(:final position),
        ))
          (
            name: name,
            point: Geographic(lon: position.x, lat: position.y),
            distance:
                (controller.toScreenLocation(
                          Geographic(lon: position.x, lat: position.y),
                        ) -
                        screenPoint)
                    .distance,
          ),
    ];
    return switch (minBy(candidates, (c) => c.distance)) {
      (:final name, :final point, distance: _) => (name: name, point: point),
      null => null,
    };
  }
}

class const _MapHeader() extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(replayExitNoticeProvider, (_, notice) {
      if (notice == null) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(notice.message)));
      ref.read(replayExitNoticeProvider.notifier).clear();
    });
    final isReplay = ref.watch(isReplayModeProvider);
    final useKmoni =
        (ref.watch(
              kyoshinMonitorSettingsProvider.select((v) => v.value?.useKmoni),
            ) ??
            false) ||
        isReplay;
    final showScale =
        ref.watch(
          kyoshinMonitorSettingsProvider.select((v) => v.value?.showScale),
        ) ??
        false;

    final kyoshinMonitorColumn = Column(
      key: const ValueKey('kyoshin_monitor_status_card'),
      mainAxisSize: .min,
      crossAxisAlignment: .start,
      children: [
        KyoshinMonitorStatusCard(
          onTap: () async => const HomeMapLayerRoute().push<void>(context),
        ),
        if (isReplay)
          const ReplayStatusCard()
        else
          const ConnectionStatusCard(),
        if (showScale)
          Padding(
            padding: CardTheme.of(context).margin ?? const EdgeInsets.all(4),
            child: const KyoshinMonitorScaleCard(),
          ),
      ],
    );

    final isDebug = ref.watch(debugProvider).value ?? false;
    final isRealtimeFocusActive = ref.watch(
      homeMapCameraStateProvider.select((state) => state.isRealtimeFocusActive),
    );

    final controllerCard = HomeMapControllerCard(
      isLocationButtonEnabled: !isRealtimeFocusActive,
      onLayerButtonTap: () async =>
          const HomeMapLayerRoute().push<void>(context),
      onLocationButtonTap: () {
        HomeMapSelectionScope.maybeOf(context)?.clearSelection();
        unawaited(ref.read(homeMapCameraStateProvider.notifier).returnToHome());
      },
      onLabelDebugButtonTap: isDebug
          ? () => HomeMapLabelDebugModal.show(context: context)
          : null,
      onDebugButtonTap: null,
    );

    return Padding(
      padding: EdgeInsets.all(context.designSystem.spacing.sm),
      child: Row(
        mainAxisAlignment: .spaceBetween,
        crossAxisAlignment: .start,
        children: [
          Flexible(
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .start,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: useKmoni
                      ? kyoshinMonitorColumn
                      : const SizedBox.shrink(),
                ),
                const HomeDebugHud(),
              ],
            ),
          ),
          controllerCard,
        ],
      ),
    );
  }
}
