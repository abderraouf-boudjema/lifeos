import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/routing/app_route.dart';
import '../core/theme/design_tokens.dart';
import '../core/widgets/app_surfaces.dart';
import '../features/ambient_audio/presentation/widgets/ambient_mini_player.dart';
import '../features/prayer/data/prayer_providers.dart';
import 'widgets/app_header.dart';
import 'widgets/app_sidebar.dart';
import 'widgets/mobile_navigation.dart';

/// Responsive application shell for LifeOS:
/// - Desktop (Linux / Web / >= 840px): Persistent collapsible sidebar +
///   command header over an atmospheric midnight-navy canvas.
/// - Mobile (Android / < 840px): Compact top bar + floating frosted bottom
///   navigation with secondary modules sheet and full safe-area handling.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  void _onSelectDestination(AppDestination destination) {
    final index = AppDestination.values.indexOf(destination);
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(prayerReminderAutoRescheduleProvider);
    final currentDestination =
        AppDestination.values[navigationShell.currentIndex];

    return LayoutBuilder(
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
                          child: SafeArea(
                            top: false,
                            bottom: false,
                            child: navigationShell,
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
                  Expanded(child: navigationShell),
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
    );
  }
}
