import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/ai/ai_chat_controller.dart';
import '../core/routing/app_route.dart';
import '../core/theme/design_tokens.dart';
import '../core/widgets/app_surfaces.dart';
import '../features/ambient_audio/presentation/widgets/ambient_mini_player.dart';
import '../features/local_assistant/presentation/widgets/ai_chat_overlay.dart';
import '../features/local_assistant/presentation/widgets/ai_floating_button.dart';
import '../features/quick_capture/presentation/quick_capture_dialog.dart';
import '../l10n/app_localizations.dart';
import 'widgets/app_header.dart';
import 'widgets/app_sidebar.dart';
import 'widgets/command_palette_dialog.dart';
import 'widgets/mobile_navigation.dart';

/// Responsive application shell for LifeOS:
/// - Desktop (Linux / Web / >= 840px): Persistent collapsible sidebar +
///   command header over an atmospheric midnight-navy canvas.
/// - Mobile (Android / < 840px): Compact top bar + floating frosted bottom
///   navigation with secondary modules sheet and full safe-area handling.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  StatefulNavigationShell get navigationShell => widget.navigationShell;
  AppDestination? _lastSyncedDestination;

  void _onSelectDestination(AppDestination destination) {
    final index = AppDestination.values.indexOf(destination);
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  void _syncActiveRouteLabel(AppDestination destination) {
    if (_lastSyncedDestination == destination) return;
    _lastSyncedDestination = destination;
    final label = destination.label(AppLocalizations.of(context));
    Future.microtask(() {
      if (!mounted) return;
      ref.read(aiActiveRouteLabelProvider.notifier).setLabel(label);
    });
  }

  void _openAssistant() {
    showLifeOsAiOverlay(context, ref);
  }

  @override
  Widget build(BuildContext context) {
    final currentDestination =
        AppDestination.values[navigationShell.currentIndex];
    _syncActiveRouteLabel(currentDestination);

    final isOverlayOpen =
        ref.watch(aiChatControllerProvider.select((s) => s.isOverlayOpen));
    final hideGlobalButton =
        isOverlayOpen || currentDestination == AppDestination.localAssistant;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            showLifeOsCommandPalette(
              context,
              onSelectDestination: _onSelectDestination,
            ),
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): () =>
            showLifeOsCommandPalette(
              context,
              onSelectDestination: _onSelectDestination,
              initialFilter: PaletteFilter.commands,
            ),
        const SingleActivator(
          LogicalKeyboardKey.keyN,
          control: true,
          shift: true,
        ): () => showQuickCaptureDialog(context),
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
        final isWide = constraints.maxWidth >= LifeOsTokens.desktopBreakpoint;

        if (isWide) {
          return Scaffold(
            body: AtmosphericBackground(
              child: Row(
                children: [
                  AppSidebar(
                    currentDestination: currentDestination,
                    onSelect: _onSelectDestination,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppHeader(
                          currentDestination: currentDestination,
                          onSelectDestination: _onSelectDestination,
                        ),
                        Expanded(
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: SafeArea(
                                  top: false,
                                  bottom: false,
                                  child: navigationShell,
                                ),
                              ),
                              PositionedDirectional(
                                end: 22,
                                bottom: 20,
                                child: AiFloatingButton(
                                  hidden: hideGlobalButton,
                                  onPressed: _openAssistant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SafeArea(
                          top: false,
                          child: AmbientMiniPlayer(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return Scaffold(
          extendBody: false,
          body: AtmosphericBackground(
            child: SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MobileTopBar(
                    currentDestination: currentDestination,
                    onSelectDestination: _onSelectDestination,
                  ),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: navigationShell),
                        PositionedDirectional(
                          end: 16,
                          bottom: 14,
                          child: AiFloatingButton(
                            hidden: hideGlobalButton,
                            onPressed: _openAssistant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const AmbientMiniPlayer(),
                ],
              ),
            ),
          ),
          bottomNavigationBar: MobileNavigation(
            currentDestination: currentDestination,
            onSelect: _onSelectDestination,
          ),
        );
      },
        ),
      ),
    );
  }
}
