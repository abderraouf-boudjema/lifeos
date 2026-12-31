import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/ambient_audio_controller.dart';
import '../domain/audio_models.dart';

/// Opens the polished Full Player overlay dialog/sheet sharing global state.
Future<void> showAmbientFullPlayerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AmbientFullPlayerSheet(),
  );
}

class AmbientFullPlayerSheet extends ConsumerStatefulWidget {
  const AmbientFullPlayerSheet({super.key});

  @override
  ConsumerState<AmbientFullPlayerSheet> createState() =>
      _AmbientFullPlayerSheetState();
}

class _AmbientFullPlayerSheetState
    extends ConsumerState<AmbientFullPlayerSheet> {
  bool _showQueue = false;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);
    final favorites = ref.watch(audioFavoritesProvider).value ?? const <String>{};
    final track = player.currentTrack;

    if (track == null) {
      return const LifeOsBottomSheet(
        title: 'Ambient Player',
        child: EmptyState(
          icon: LifeOsIcons.sparkles,
          title: 'Nothing playing',
          subtitle: 'Choose a track from the Ambient Audio library to begin.',
        ),
      );
    }

    final isFav = favorites.contains(track.id);
    final accent = track.category.color;
    final durSec = player.duration.inSeconds.toDouble();
    final posSec = player.position.inSeconds.toDouble().clamp(
          0.0,
          durSec > 0 ? durSec : 1.0,
        );

    return LifeOsBottomSheet(
      title: _showQueue ? 'Playback Queue (${player.queue.length})' : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: _showQueue
            ? _QueuePanel(
                player: player,
                onBack: () => setState(() => _showQueue = false),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header row
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: LifeOsTokens.borderRadius(
                            LifeOsTokens.radiusFull,
                          ),
                        ),
                        child: Text(
                          track.category.label.toUpperCase(),
                          style: LifeOsTokens.sectionOverline(
                            color: accent,
                            size: 10,
                          ),
                        ),
                      ),
                      const Spacer(),
                      LifeOsIconButton(
                        icon: LifeOsIcons.list,
                        tooltip: 'View queue',
                        onPressed: () => setState(() => _showQueue = true),
                      ),
                      LifeOsIconButton(
                        icon: LifeOsIcons.close,
                        tooltip: 'Close player',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Sculpted ambient artwork emblem
                  Container(
                    width: 148,
                    height: 148,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: accent.withValues(
                          alpha: player.isPlaying ? 0.55 : 0.25,
                        ),
                        width: 1.6,
                      ),
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: 0.28),
                          surfaces.cardElevated,
                          LifeOsTokens.bgPrimary,
                        ],
                      ),
                      boxShadow: player.isPlaying
                          ? LifeOsTokens.glow(
                              color: accent,
                              blurRadius: 28,
                              opacity: 0.28,
                            )
                          : null,
                    ),
                    child: Icon(
                      track.category.icon,
                      size: 46,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Track info (Surah & reciter prominent for Quran)
                  Text(
                    track.isQuran && track.surahName != null
                        ? 'Surah ${track.surahName}'
                        : track.title,
                    textAlign: TextAlign.center,
                    style: LifeOsTokens.heading1(
                      color: Theme.of(context).colorScheme.onSurface,
                      size: 21,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    track.isQuran
                        ? '${track.artistOrReciter}${track.collection != null ? ' · ${track.collection}' : ''}'
                        : track.artistOrReciter,
                    textAlign: TextAlign.center,
                    style: LifeOsTokens.bodySmall(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    track.licenseLabel,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 10.5,
                    ),
                  ),

                  if (player.errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      player.errorMessage!,
                      textAlign: TextAlign.center,
                      style: LifeOsTokens.caption(
                        color: LifeOsTokens.error,
                        size: 11.5,
                      ),
                    ),
                  ],

                  const SizedBox(height: 18),

                  // Progress / Seek slider
                  Slider(
                    value: posSec,
                    max: durSec > 0 ? durSec : 1.0,
                    activeColor: accent,
                    inactiveColor: surfaces.subtleBorder,
                    onChanged: (v) =>
                        controller.seek(Duration(seconds: v.round())),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        Text(
                          formatAudioDuration(player.position),
                          style: LifeOsTokens.numeric(
                            color: surfaces.textMuted,
                            size: 11.5,
                            weight: LifeOsTokens.weightRegular,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          track.isLoopingAmbience
                              ? 'Loop · ${formatAudioDuration(player.duration)}'
                              : formatAudioDuration(player.duration),
                          style: LifeOsTokens.numeric(
                            color: surfaces.textMuted,
                            size: 11.5,
                            weight: LifeOsTokens.weightRegular,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Main transport controls
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      LifeOsIconButton(
                        icon: LifeOsIcons.habits,
                        tooltip: player.shuffle ? 'Shuffle on' : 'Shuffle off',
                        color: player.shuffle ? accent : surfaces.textMuted,
                        onPressed: controller.toggleShuffle,
                      ),
                      const SizedBox(width: 12),
                      LifeOsIconButton(
                        icon: LifeOsIcons.chevronLeft,
                        tooltip: 'Previous',
                        size: 40,
                        iconSize: 22,
                        onPressed: controller.previous,
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: LifeOsTokens.bgPrimary,
                            shape: const CircleBorder(),
                            padding: EdgeInsets.zero,
                          ),
                          onPressed: controller.togglePlayPause,
                          child: Icon(
                            player.isPlaying
                                ? LifeOsIcons.pause
                                : LifeOsIcons.play,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      LifeOsIconButton(
                        icon: LifeOsIcons.chevronRight,
                        tooltip: 'Next',
                        size: 40,
                        iconSize: 22,
                        onPressed: controller.next,
                      ),
                      const SizedBox(width: 12),
                      LifeOsIconButton(
                        icon: LifeOsIcons.revision,
                        tooltip: player.repeatMode.label,
                        color: player.repeatMode == AudioRepeatMode.off
                            ? surfaces.textMuted
                            : accent,
                        onPressed: controller.cycleRepeatMode,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Secondary bar: Favorite, Volume, Sleep Timer
                  Row(
                    children: [
                      LifeOsIconButton(
                        icon: LifeOsIcons.heart,
                        tooltip: isFav
                            ? 'Remove from favorites'
                            : 'Add to favorites',
                        color: isFav ? LifeOsTokens.error : surfaces.textMuted,
                        onPressed: () => ref
                            .read(ambientAudioRepositoryProvider)
                            .toggleFavorite(
                              trackId: track.id,
                              nowUtc: DateTime.now().toUtc(),
                            ),
                      ),
                      Expanded(
                        child: Slider(
                          value: player.volume,
                          activeColor: accent,
                          inactiveColor: surfaces.subtleBorder,
                          onChanged: controller.setVolume,
                        ),
                      ),
                      PopupMenuButton<int>(
                        tooltip: 'Sleep timer',
                        onSelected: controller.setSleepTimer,
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 0, child: Text('Off')),
                          PopupMenuItem(value: 15, child: Text('15 min')),
                          PopupMenuItem(value: 30, child: Text('30 min')),
                          PopupMenuItem(value: 45, child: Text('45 min')),
                          PopupMenuItem(value: 60, child: Text('60 min')),
                          PopupMenuItem(value: 90, child: Text('90 min')),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                LifeOsIcons.moon,
                                size: 15,
                                color: player.sleepTimerEndsAt != null
                                    ? accent
                                    : surfaces.textMuted,
                              ),
                              if (player.sleepTimerEndsAt != null) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '${player.sleepTimerEndsAt!.difference(DateTime.now()).inMinutes.clamp(1, 99)}m',
                                  style: LifeOsTokens.caption(
                                    color: accent,
                                    size: 11,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}

class _QueuePanel extends ConsumerWidget {
  const _QueuePanel({required this.player, required this.onBack});

  final AudioPlayerState player;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(ambientAudioControllerProvider.notifier);
    final surfaces = LifeOsSurfaceColors.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: GhostButton(
            icon: LifeOsIcons.arrowLeft,
            onPressed: onBack,
            child: const Text('Back to player'),
          ),
        ),
        const SizedBox(height: 8),
        if (player.queue.isEmpty)
          const EmptyState(
            icon: LifeOsIcons.list,
            title: 'Queue is empty',
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: player.queue.length,
              itemBuilder: (context, i) {
                final t = player.queue[i];
                final current = player.currentTrack?.id == t.id;
                return ListTile(
                  dense: true,
                  leading: Icon(
                    current ? LifeOsIcons.play : t.category.icon,
                    size: 15,
                    color: current ? t.category.color : surfaces.textMuted,
                  ),
                  title: Text(
                    t.title,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: current
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: current
                              ? LifeOsTokens.weightSemibold
                              : LifeOsTokens.weightRegular,
                        ),
                  ),
                  subtitle: Text(
                    t.artistOrReciter,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 11,
                    ),
                  ),
                  trailing: LifeOsIconButton(
                    icon: LifeOsIcons.close,
                    tooltip: 'Remove from queue',
                    size: 26,
                    iconSize: 13,
                    onPressed: () => controller.removeFromQueue(t.id),
                  ),
                  onTap: () => controller.playTrack(t, queue: player.queue),
                );
              },
            ),
          ),
      ],
    );
  }
}
