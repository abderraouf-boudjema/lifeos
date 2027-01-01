import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class LinuxAutostartStatus {
  const LinuxAutostartStatus({
    required this.supported,
    required this.enabled,
    required this.startMinimized,
    required this.autostartPath,
  });

  final bool supported;
  final bool enabled;
  final bool startMinimized;
  final String autostartPath;
}

/// Platform-isolated Linux Desktop Integration (XDG autostart, desktop entry,
/// and global shortcut bindings documentation).
/// Never couples Linux specifics to core business logic.
class LinuxDesktopService {
  const LinuxDesktopService();

  bool get isLinuxDesktop => !kIsWeb && Platform.isLinux;

  String get _home => Platform.environment['HOME'] ?? '/tmp';
  String get autostartFilePath => '$_home/.config/autostart/lifeos.desktop';
  String get desktopEntryPath =>
      '$_home/.local/share/applications/lifeos.desktop';

  Future<LinuxAutostartStatus> getAutostartStatus() async {
    if (!isLinuxDesktop) {
      return const LinuxAutostartStatus(
        supported: false,
        enabled: false,
        startMinimized: false,
        autostartPath: '',
      );
    }
    final file = File(autostartFilePath);
    if (!await file.exists()) {
      return LinuxAutostartStatus(
        supported: true,
        enabled: false,
        startMinimized: false,
        autostartPath: autostartFilePath,
      );
    }
    final content = await file.readAsString();
    return LinuxAutostartStatus(
      supported: true,
      enabled: true,
      startMinimized: content.contains('--minimized'),
      autostartPath: autostartFilePath,
    );
  }

  Future<LinuxAutostartStatus> configureAutostart({
    required bool enabled,
    required bool startMinimized,
  }) async {
    if (!isLinuxDesktop) {
      return getAutostartStatus();
    }
    final file = File(autostartFilePath);
    if (!enabled) {
      if (await file.exists()) {
        await file.delete();
      }
      return getAutostartStatus();
    }

    await file.parent.create(recursive: true);
    final execCmd = startMinimized
        ? '$_home/.local/bin/lifeos --minimized'
        : '$_home/.local/bin/lifeos';
    final desktopContent = '''[Desktop Entry]
Type=Application
Name=LifeOS
Comment=Unified Personal Digital Environment & Study Ecosystem
Exec=$execCmd
Icon=lifeos
Terminal=false
Categories=Utility;Education;
X-GNOME-Autostart-enabled=true
''';
    await file.writeAsString(desktopContent);
    return getAutostartStatus();
  }

  Future<void> installDesktopEntry() async {
    if (!isLinuxDesktop) return;
    final file = File(desktopEntryPath);
    await file.parent.create(recursive: true);
    final content = '''[Desktop Entry]
Type=Application
Name=LifeOS
Comment=Personal Digital Environment & Study Ecosystem
Exec=$_home/.local/bin/lifeos %U
Icon=lifeos
Terminal=false
Categories=Utility;Education;Productivity;
StartupWMClass=lifeos
''';
    await file.writeAsString(content);
  }
}

final linuxDesktopServiceProvider = Provider<LinuxDesktopService>((ref) {
  return const LinuxDesktopService();
});
