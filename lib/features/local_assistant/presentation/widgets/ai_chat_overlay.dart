import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/ai/ai_chat_controller.dart';
import '../../../../core/theme/app_theme.dart';
import 'ai_chat_panel.dart';

/// Opens the responsive LifeOS AI chat overlay without navigating away from the
/// active screen.
///
/// - Desktop (`>= 840px`): floating glass-bordered side panel at bottom-end.
/// - Tablet (`600–839px`): centered elevated modal card.
/// - Mobile (`< 600px`): rounded bottom sheet respecting the keyboard.
Future<void> showLifeOsAiOverlay(
  BuildContext context,
  WidgetRef ref,
) async {
  ref.read(aiChatControllerProvider.notifier).setOverlayOpen(true);
  try {
    final width = MediaQuery.sizeOf(context).width;
    if (width < 600) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: LifeOsTokens.overlayDim,
        builder: (sheetContext) {
          final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
          final sheetHeight =
              (MediaQuery.sizeOf(sheetContext).height * 0.84).clamp(360.0, 760.0);
          return Padding(
            padding: EdgeInsets.only(bottom: bottomInset),
            child: SizedBox(
              height: sheetHeight,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(LifeOsTokens.radiusXl),
                ),
                child: AiChatPanel(
                  showBorder: true,
                  onClose: () => Navigator.of(sheetContext).pop(),
                ),
              ),
            ),
          );
        },
      );
      return;
    }

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close LifeOS AI',
      barrierColor: Colors.black.withValues(alpha: 0.42),
      transitionDuration: LifeOsTokens.animNormal,
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        final size = MediaQuery.sizeOf(dialogContext);
        final isDesktop = size.width >= LifeOsTokens.desktopBreakpoint;
        final panelWidth = isDesktop
            ? 440.0
            : (size.width - 48).clamp(340.0, 560.0);
        final panelHeight = (size.height - (isDesktop ? 88 : 96))
            .clamp(380.0, isDesktop ? 720.0 : 700.0);

        final panel = Material(
          color: Colors.transparent,
          child: Container(
            width: panelWidth,
            height: panelHeight,
            decoration: BoxDecoration(
              borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusXl),
              border: Border.all(
                color: LifeOsTokens.secondary.withValues(alpha: 0.28),
              ),
              boxShadow: [
                ...LifeOsTokens.shadowLg,
                BoxShadow(
                  color: LifeOsTokens.secondary.withValues(alpha: 0.14),
                  blurRadius: 32,
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: AiChatPanel(
              onClose: () => Navigator.of(dialogContext).pop(),
            ),
          ),
        );

        if (isDesktop) {
          return SafeArea(
            child: Align(
              alignment: AlignmentDirectional.bottomEnd,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(0, 16, 22, 22),
                child: panel,
              ),
            ),
          );
        }

        return SafeArea(
          child: Center(child: panel),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: LifeOsTokens.curveStandard,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
              child: child,
            ),
          ),
        );
      },
    );
  } finally {
    if (context.mounted) {
      ref.read(aiChatControllerProvider.notifier).setOverlayOpen(false);
    }
  }
}
