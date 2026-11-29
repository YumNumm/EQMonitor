import 'dart:ui' show lerpDouble;

import 'package:eqmonitor/core/designsystem/design_system_build_context_x.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:m3e_core/m3e_core.dart';
import 'package:material_ui/material_ui.dart';

typedef MapIconLegendEntry = ({
  String label,
  BorderRadius borderRadius,
  Widget icon,
});

class const MapIconLegend({
  required final String label,
  required final List<MapIconLegendEntry> entries,
  super.key,
}) extends HookWidget {
  static const iconSize = 24.0;

  @override
  Widget build(BuildContext context) {
    final expanded = useState(true);
    final animation = useAnimationController(
      initialValue: 1,
      lowerBound: -0.2,
      upperBound: 1.2,
    );
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final designSystem = context.designSystem;
    final spacing = designSystem.spacing;
    const motion = M3EMotion.expressiveSpatialDefault;
    final spring = useMemoized(
      () => SpringDescription.withDampingRatio(
        mass: 1,
        stiffness: motion.stiffness,
        ratio: motion.damping,
      ),
    );
    useEffect(() {
      if (disableAnimations) {
        animation.stop();
        animation.value = expanded.value ? 1 : 0;
      }
      return null;
    }, [disableAnimations, expanded.value]);

    if (entries.isEmpty) {
      return const SizedBox.shrink();
    }

    final visibleStackCount = entries.length.clamp(1, 3);
    final stackedWidth = iconSize + (visibleStackCount - 1) * spacing.sm;
    final expandedWidth =
        entries.length * iconSize + (entries.length - 1) * spacing.xs;
    return Semantics(
      expanded: expanded.value,
      child: M3EButton(
        style: .tonal,
        semanticLabel:
            '$labelの凡例、${entries.map((entry) => entry.label).join('、')}',
        tooltip: expanded.value ? '凡例を折りたたむ' : '凡例を展開',
        decoration: M3EButtonDecoration.styleFrom(
          backgroundColor: designSystem.colorTheme.surface.withValues(
            alpha: 0.9,
          ),
          foregroundColor: designSystem.colorTheme.onSurface,
          elevation: 2,
          padding: EdgeInsets.all(spacing.sm),
          minimumSize: const Size(48, 48),
          borderRadius: designSystem.shape.card,
          motion: motion,
          haptic: .light,
        ),
        onPressed: () async {
          expanded.value = !expanded.value;
          final target = expanded.value ? 1.0 : 0.0;
          if (disableAnimations) {
            animation.value = target;
            return;
          }
          try {
            await animation
                .animateWith(
                  SpringSimulation(
                    spring,
                    animation.value,
                    target,
                    animation.velocity,
                  ),
                )
                .orCancel;
          } on TickerCanceled {
            // 連続タップや画面を閉じる操作で中断されたアニメーション。
          }
        },
        child: ExcludeSemantics(
          child: FittedBox(
            fit: .scaleDown,
            child: AnimatedBuilder(
              animation: animation,
              builder: (context, child) {
                final progress = animation.value;
                final shadowOpacity = entries.length > 1
                    ? 0.2 * (1 - progress.clamp(0.0, 1.0))
                    : 0.0;
                return SizedBox(
                  width: lerpDouble(stackedWidth, expandedWidth, progress),
                  height: iconSize,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var index = entries.length - 1; index >= 0; index--)
                        Positioned(
                          left: lerpDouble(
                            index.clamp(0, 2) * spacing.sm,
                            index * (iconSize + spacing.xs),
                            progress,
                          ),
                          child: Opacity(
                            opacity: index < 3 ? 1 : progress.clamp(0.0, 1.0),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: entries[index].borderRadius,
                                boxShadow: [
                                  if (shadowOpacity > 0)
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: shadowOpacity,
                                      ),
                                      blurRadius: spacing.xs,
                                      offset: Offset(0, spacing.xs / 4),
                                    ),
                                ],
                              ),
                              child: entries[index].icon,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
