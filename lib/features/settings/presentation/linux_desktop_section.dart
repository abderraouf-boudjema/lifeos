import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/linux_desktop_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';

class LinuxDesktopSection extends ConsumerStatefulWidget {
  const LinuxDesktopSection({super.key});

  @override
  ConsumerState<LinuxDesktopSection> createState() =>
      _LinuxDesktopSectionState();
}

class _LinuxDesktopSectionState extends ConsumerState<LinuxDesktopSection> {
  LinuxAutostartStatus? _status;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await ref.read(linuxDesktopServiceProvider).getAutostartStatus();
    if (mounted) setState(() => _status = s);
  }

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final st = _status;

    return DashboardCard(
      title: 'Linux Desktop Integration',
      subtitle: 'Autostart, desktop launcher & keyboard shortcuts',
      icon: LifeOsIcons.monitor,
      iconColor: LifeOsTokens.highlightCyan,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (st == null)
            Text(
              'Checking desktop status...',
              style: LifeOsTokens.caption(color: surfaces.textMuted),
            )
          else if (!st.supported)
            Text(
              'Linux desktop integration is only active on Linux desktop builds.',
              style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
            )
          else ...[
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Launch LifeOS at login'),
              subtitle: Text(
                st.enabled
                    ? 'Autostart enabled (${st.autostartPath})'
                    : 'Not registered in ~/.config/autostart',
              ),
              value: st.enabled,
              onChanged: (v) async {
                final next = await ref
                    .read(linuxDesktopServiceProvider)
                    .configureAutostart(
                      enabled: v,
                      startMinimized: st.startMinimized,
                    );
                if (mounted) {
                  setState(() {
                    _status = next;
                    _notice = v
                        ? 'Autostart enabled at login.'
                        : 'Autostart removed.';
                  });
                }
              },
            ),
            if (st.enabled)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start minimized'),
                value: st.startMinimized,
                onChanged: (v) async {
                  final next = await ref
                      .read(linuxDesktopServiceProvider)
                      .configureAutostart(
                        enabled: true,
                        startMinimized: v,
                      );
                  if (mounted) setState(() => _status = next);
                },
              ),
            const SizedBox(height: 8),
            SecondaryButton(
              onPressed: () async {
                await ref
                    .read(linuxDesktopServiceProvider)
                    .installDesktopEntry();
                if (mounted) {
                  setState(
                    () => _notice =
                        'Installed ~/.local/share/applications/lifeos.desktop',
                  );
                }
              },
              child: const Text('Install Application Launcher (.desktop)'),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'In-App Shortcuts: Ctrl+K (Universal Search) · Ctrl+P (Command Palette) · Ctrl+Shift+N (Quick Capture)\n'
            'Recommended WM / i3 Global Bindings: Ctrl+Alt+L → lifeos · Ctrl+Alt+N → Quick Capture · Ctrl+Alt+F → Focus Room',
            style: LifeOsTokens.caption(color: surfaces.textMuted),
          ),
          if (_notice != null) ...[
            const SizedBox(height: 6),
            Text(
              _notice!,
              style: LifeOsTokens.caption(color: LifeOsTokens.success),
            ),
          ],
        ],
      ),
    );
  }
}
