import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ai/ai_chat_controller.dart';
import '../../../../core/ai/ai_settings.dart';
import '../../../../core/theme/app_theme.dart';

/// Persistent circular floating action button that opens LifeOS AI without
/// navigating away from the current module.
///
/// Features:
/// - Existing LifeOS dark theme with restrained purple/cyan accent gradient.
/// - Subtle entrance breathe on mount (finite cycles so battery stays calm and
///   widget tests settle naturally).
/// - Smooth hover, press, and open/hide transitions.
/// - Live connection dot: green (connected), amber (connecting), grey (offline).
class AiFloatingButton extends ConsumerStatefulWidget {
  const AiFloatingButton({
    super.key,
    required this.onPressed,
    this.hidden = false,
  });

  final VoidCallback onPressed;
  final bool hidden;

  @override
  ConsumerState<AiFloatingButton> createState() => _AiFloatingButtonState();
}

class _AiFloatingButtonState extends ConsumerState<AiFloatingButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;
  bool _hovered = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _pulseAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: 1)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1, end: 0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0, end: 0.7)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.7, end: 0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
    ]).animate(_pulseController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (!disableAnimations && !_pulseController.isAnimating && !_pulseController.isCompleted) {
      _pulseController.forward();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(aiSettingsProvider);
    final connection = ref.watch(aiConnectionProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaces = LifeOsSurfaceColors.of(context);

    if (!settings.enabled) {
      return const SizedBox.shrink();
    }

    final statusColor = switch (connection.status) {
      AiConnectionStatus.connected => LifeOsTokens.success,
      AiConnectionStatus.connecting => LifeOsTokens.warning,
      AiConnectionStatus.disconnected || AiConnectionStatus.disabled =>
        LifeOsTokens.textMuted,
    };

    final targetScale = widget.hidden
        ? 0.72
        : _pressed
            ? 0.93
            : _hovered
                ? 1.07
                : 1.0;

    return IgnorePointer(
      ignoring: widget.hidden,
      child: AnimatedOpacity(
        duration: LifeOsTokens.animNormal,
        curve: LifeOsTokens.curveStandard,
        opacity: widget.hidden ? 0 : 1,
        child: AnimatedScale(
          duration: LifeOsTokens.animFast,
          curve: LifeOsTokens.curveStandard,
          scale: targetScale,
          child: Semantics(
            button: true,
            label: 'Open LifeOS AI assistant (${connection.status.label})',
            child: Tooltip(
              message: 'LifeOS AI · ${connection.status.label}',
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => _hovered = true),
                onExit: (_) => setState(() {
                  _hovered = false;
                  _pressed = false;
                }),
                child: GestureDetector(
                  onTapDown: (_) => setState(() => _pressed = true),
                  onTapUp: (_) => setState(() => _pressed = false),
                  onTapCancel: () => setState(() => _pressed = false),
                  onTap: widget.onPressed,
                  child: AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      final pulse = _pulseAnimation.value;
                      return SizedBox(
                        width: 60,
                        height: 60,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            // Subtle ambient purple/cyan glow halo.
                            Container(
                              width: 56 + (pulse * 6),
                              height: 56 + (pulse * 6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: LifeOsTokens.secondary.withValues(
                                      alpha: (isDark ? 0.24 : 0.16) +
                                          (pulse * 0.14) +
                                          (_hovered ? 0.12 : 0),
                                    ),
                                    blurRadius: 18 + (pulse * 8) + (_hovered ? 4 : 0),
                                    spreadRadius: pulse * 1.5,
                                  ),
                                  BoxShadow(
                                    color: LifeOsTokens.highlightCyan.withValues(
                                      alpha: (isDark ? 0.14 : 0.1) +
                                          (pulse * 0.08) +
                                          (_hovered ? 0.08 : 0),
                                    ),
                                    blurRadius: 12,
                                    offset: const Offset(2, 3),
                                  ),
                                ],
                              ),
                            ),
                            child!,
                            // Small connection indicator dot.
                            PositionedDirectional(
                              bottom: 3,
                              end: 3,
                              child: AnimatedContainer(
                                duration: LifeOsTokens.animNormal,
                                width: 14,
                                height: 14,
                                decoration: BoxDecoration(
                                  color: statusColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isDark
                                        ? LifeOsTokens.bgPrimary
                                        : surfaces.cardBackground,
                                    width: 2.2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: statusColor.withValues(alpha: 0.45),
                                      blurRadius: 6,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Container(
                      width: 54,
                      height: 54,
                      padding: const EdgeInsets.all(1.8),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            LifeOsTokens.secondary,
                            LifeOsTokens.primary,
                            LifeOsTokens.highlightCyan,
                          ],
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? const [
                                    Color(0xFF1A1730),
                                    Color(0xFF10131E),
                                  ]
                                : const [
                                    Color(0xFF5A5CE0),
                                    Color(0xFF3E45B8),
                                  ],
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            LifeOsIcons.sparkles,
                            size: 22,
                            color: isDark
                                ? LifeOsTokens.highlightCyan
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
