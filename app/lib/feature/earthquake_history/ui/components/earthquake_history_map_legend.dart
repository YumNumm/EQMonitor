import 'package:collection/collection.dart';
import 'package:eqmonitor/core/component/intenisty/jma_intensity_icon.dart';
import 'package:eqmonitor/core/component/intenisty/jma_lpgm_intensity_icon.dart';
import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:eqmonitor/core/gen/fonts.gen.dart';
import 'package:eqmonitor/core/model/intensity/jma_intensity.dart';
import 'package:eqmonitor/core/model/intensity/jma_lpgm_intensity.dart';
import 'package:eqmonitor/core/theme/model/estimated_intensity_colors.dart';
import 'package:eqmonitor/feature/earthquake_history/data/logic/estimated_intensity_dem_color_resolver.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/earthquake_intensity.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/estimated_intensity_dem_palette.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/intensity_display_mode.dart';
import 'package:eqmonitor/feature/earthquake_history/data/model/shindo_db_intensity_tree.dart';
import 'package:eqmonitor/feature/earthquake_history/ui/components/shindo_db_intensity_class_icon.dart';
import 'package:eqmonitor/feature/kyoshin_monitor/data/provider/kyoshin_color_map.dart';
import 'package:eqmonitor/feature/map/ui/map_icon_legend.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class const EarthquakeHistoryMapLegend({
  required final EarthquakeIntensity? intensity,
  final IntensityDisplayMode displayMode = IntensityDisplayMode.jma,
  final ShindoDbIntensityTree? shindoDbTree,
  final EstimatedIntensityDemPalette? estimatedIntensityScalePalette,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final tree = shindoDbTree;
    if (tree != null) {
      return _ShindoDbLegend(tree: tree);
    }
    return switch ((displayMode, estimatedIntensityScalePalette)) {
      (.jma, _) => _JmaLegend(intensity: intensity),
      (.lpgm, _) => _LpgmLegend(intensity: intensity),
      (.estimated, final palette?) => _EstimatedIntensityScaleBarLegend(
        palette: palette,
      ),
      (.estimated, null) => const _JmaLegend(estimated: true),
    };
  }
}

class const _EstimatedIntensityScaleBarLegend({
  required final EstimatedIntensityDemPalette palette,
}) extends ConsumerWidget {
  static const _barWidth = 144.0;
  static const _barHeight = 8.0;
  static const _tickTenths = [40, 50, 60, 70];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final designSystem = context.designSystem;
    final colorTheme = designSystem.colorTheme;
    final spacing = designSystem.spacing;
    final colors = EstimatedIntensityDemColorResolver(
      displayMode: .tenth,
      palette: palette,
      classColors: colorTheme.estimatedIntensity,
      kyoshinColorMap: ref.watch(kyoshinColorMapProvider),
    ).scaleColors();
    final titleStyle = designSystem.typography.monoSmall.copyWith(
      textBaseline: .alphabetic,
      fontWeight: .w700,
      fontFamily: FontFamily.googleSansCode,
      fontFamilyFallback: [FontFamily.notoSansJP],
    );
    final labelStyle = designSystem.typography.monoSmall.copyWith(
      textBaseline: .alphabetic,
      fontSize: 10,
      fontFamily: FontFamily.googleSansCode,
      fontFamilyFallback: [FontFamily.notoSansJP],
      color: colorTheme.onSurface,
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final labelPainter = TextPainter(
      text: TextSpan(text: '0', style: labelStyle),
      textDirection: .ltr,
      textScaler: textScaler,
    )..layout();
    final labelSize = labelPainter.size;
    labelPainter.dispose();

    return Semantics(
      label:
          '計測震度の凡例、${switch (palette) {
            .intensityGradient => '震度配色のグラデーション',
            .kyoshinMonitor => '強震モニタの配色',
          }}、3.5から7.0',
      child: ExcludeSemantics(
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.md,
          ),
          decoration: BoxDecoration(
            color: colorTheme.surfaceContainerHigh.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(designSystem.shape.md),
            border: Border.all(color: colorTheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,
            children: [
              Text('計測震度', style: titleStyle),
              SizedBox(height: spacing.sm),
              CustomPaint(
                size: Size(
                  _barWidth + labelSize.width,
                  _barHeight +
                      _ScaleBarLegendPainter.labelOffset +
                      labelSize.height,
                ),
                painter: _ScaleBarLegendPainter(
                  colors: colors,
                  barRect: Rect.fromLTWH(
                    labelSize.width / 2,
                    0,
                    _barWidth,
                    _barHeight,
                  ),
                  tickTenths: _tickTenths,
                  labelStyle: labelStyle,
                  tickColor: colorTheme.onSurface,
                  textScaler: textScaler,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class const _ScaleBarLegendPainter({
  required final List<Color> colors,
  required final Rect barRect,
  required final List<int> tickTenths,
  required final TextStyle labelStyle,
  required final Color tickColor,
  required final TextScaler textScaler,
}) extends CustomPainter {
  static const labelOffset = 6.0;
  static const tickLength = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    final segmentWidth = barRect.width / colors.length;
    for (final (index, color) in colors.indexed) {
      canvas.drawRect(
        Rect.fromLTRB(
          barRect.left + index * segmentWidth,
          barRect.top,
          barRect.left + (index + 1) * segmentWidth,
          barRect.bottom,
        ),
        Paint()
          ..color = color
          ..isAntiAlias = false,
      );
    }

    final tickPaint = Paint()
      ..color = tickColor
      ..strokeWidth = 1.0
      ..style = .stroke;
    final textPainter = TextPainter(
      textDirection: .ltr,
      textAlign: .center,
      textScaler: textScaler,
    );
    for (final tenths in tickTenths) {
      final x =
          barRect.left +
          (tenths - EstimatedIntensityDemColorResolver.minTenths + 0.5) *
              segmentWidth;
      canvas.drawLine(
        Offset(x, barRect.bottom),
        Offset(x, barRect.bottom + tickLength),
        tickPaint,
      );
      textPainter
        ..text = TextSpan(text: '${tenths ~/ 10}', style: labelStyle)
        ..layout()
        ..paint(
          canvas,
          Offset(x - textPainter.width / 2, barRect.bottom + labelOffset),
        );
    }
    textPainter.dispose();
  }

  @override
  bool shouldRepaint(covariant _ScaleBarLegendPainter oldDelegate) =>
      !const ListEquality<Color>().equals(colors, oldDelegate.colors) ||
      barRect != oldDelegate.barRect ||
      tickTenths != oldDelegate.tickTenths ||
      labelStyle != oldDelegate.labelStyle ||
      tickColor != oldDelegate.tickColor ||
      textScaler != oldDelegate.textScaler;
}

class const _JmaLegend({
  final EarthquakeIntensity? intensity,
  final bool estimated = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final levels = estimated
        ? <JmaIntensity>[
            .four,
            .fiveLower,
            .fiveUpper,
            .sixLower,
            .sixUpper,
            .seven,
          ]
        : switch (intensity) {
            final current? => {
              ...current.intensityTree.keys,
              ...current.regions.keys,
              if (current.maxIntensity != JmaIntensity.unknown)
                current.maxIntensity,
            }.toList(),
            null => <JmaIntensity>[],
          };
    levels.sort((a, b) => b.orderIndex.compareTo(a.orderIndex));
    final estimatedColors = context.designSystem.colorTheme.estimatedIntensity;
    return MapIconLegend(
      label: estimated ? '推計震度' : '震度',
      entries: [
        for (final level in levels.where(
          (level) => level != JmaIntensity.fiveUnknown,
        ))
          (
            label: '震度${level.mainText}${level.suffix}',
            borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 4),
            icon: JmaIntensityIcon(
              intensity: level,
              type: .filled,
              size: MapIconLegend.iconSize,
              colorEntry: estimated
                  ? estimatedColors.fromJmaIntensity(level)
                  : null,
            ),
          ),
      ],
    );
  }
}

class const _LpgmLegend({required final EarthquakeIntensity? intensity})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final levels = switch (intensity) {
      final current? => {
        ...current.lpgmIntensityTree.keys,
        if (current.maxLpgmIntensity case final maximum?) maximum,
      }.where((level) => level != JmaLpgmIntensity.zero).toList(),
      null => <JmaLpgmIntensity>[],
    };
    levels.sort((a, b) => b.index.compareTo(a.index));
    return MapIconLegend(
      label: '長周期地震動階級',
      entries: [
        for (final level in levels)
          (
            label: '階級${level.label}',
            borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 5),
            icon: JmaLpgmIntensityIcon(
              intensity: level,
              type: .filled,
              size: MapIconLegend.iconSize,
            ),
          ),
      ],
    );
  }
}

class const _ShindoDbLegend({required final ShindoDbIntensityTree tree})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final classes = tree.tree.keys.toList()
      ..sort((a, b) => b.orderIndex.compareTo(a.orderIndex));
    final colorTheme = context.designSystem.colorTheme;
    return MapIconLegend(
      label: '震度',
      entries: [
        for (final cls in classes.where((cls) => cls.colorJmaIntensity != null))
          (
            label: cls.sectionTitle,
            borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 4),
            icon: ShindoDbIntensityClassIcon(
              intensityClass: cls,
              size: MapIconLegend.iconSize,
            ),
          ),
        if (classes.any((cls) => cls.colorJmaIntensity == null))
          (
            label: '震度不明',
            borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 4),
            icon: Container(
              width: MapIconLegend.iconSize,
              height: MapIconLegend.iconSize,
              decoration: BoxDecoration(
                color: colorTheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(MapIconLegend.iconSize / 4),
              ),
              child: Center(
                child: Text(
                  '?',
                  style: TextStyle(
                    color: colorTheme.onSurface,
                    fontSize: MapIconLegend.iconSize / 2,
                    fontWeight: .bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
