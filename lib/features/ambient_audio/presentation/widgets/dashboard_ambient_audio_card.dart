import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../../l10n/app_localizations.dart';
import '../../data/ambient_audio_controller.dart';
import '../../domain/audio_models.dart';
import '../ambient_full_player_screen.dart';

/// Compact Ambient Audio widget integrated directly into the Main LifeOS
/// Dashboard, reflecting the single global playback state.
class DashboardAmbientAudioCard extends ConsumerWidget {
  const DashboardAmbientAudioCard({
    super.key,
    required this.onOpenLibrary,
  });

  final VoidCallback onOpenLibrary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);
    final track = player.currentTrack;

    return DashboardCard(
      title: 'Ambient Audio',
      subtitle: track == null
          ? 'Offline focus soundscapes'
          : (track.isQuran && track.surahName != null
              ? 'Quran · Surah ${track.surahName}'
              : '${track.category.label} · ${track.artistOrReciter}'),
      icon: LifeOsIcons.sparkles,
      iconColor: track?.category.color ?? LifeOsTokens.secondary,
      actionLabel: 'Library',
      onAction: onOpenLibrary,
      child: track == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  AppLocalizations.of(context).audioDashboardEmptySubtitle,
                  style: LifeOsTokens.caption(
                    color: surfaces.textMuted,
                    size: 12,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cat in [
                      AudioCategory.lofi,
                      AudioCategory.nature,
                    ])
                      SecondaryButton(
                        height: 32,
                        icon: cat.icon,
                        borderColor: cat.color.withValues(alpha: 0.35),
                        foregroundColor: cat.color,
                        onPressed: () => controller.playCategoryQuick(cat),
                        child: Text(cat.label),
                      ),
                    GhostButton(
                      icon: LifeOsIcons.quran,
                      color: AudioCategory.quran.color,
                      onPressed: onOpenLibrary,
                      child: const Text('Quran'),
                    ),
                  ],
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: () => showAmbientFullPlayerSheet(context),
                  borderRadius:
                      LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: track.category.color.withValues(alpha: 0.14),
                          borderRadius:
                              LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                          border: Border.all(
                            color: track.category.color.withValues(alpha: 0.32),
                          ),
                        ),
                        child: Icon(
                          track.category.icon,
                          size: 18,
                          color: track.category.color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              player.status == AudioPlaybackStatus.error
                                  ? (player.errorMessage ?? 'Audio unavailable')
                                  : '${formatAudioDuration(player.position)} / ${formatAudioDuration(player.duration)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: LifeOsTokens.caption(
                                color: player.status == AudioPlaybackStatus.error
                                    ? LifeOsTokens.error
                                    : surfaces.textMuted,
                                size: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      LifeOsIconButton(
                        icon: player.isPlaying
                            ? LifeOsIcons.pause
                            : LifeOsIcons.play,
                        tooltip: player.isPlaying ? 'Pause' : 'Play',
                        size: 34,
                        iconSize: 16,
                        color: track.category.color,
                        showBorder: true,
                        borderColor:
                            track.category.color.withValues(alpha: 0.4),
                        onPressed: controller.togglePlayPause,
                      ),
                      const SizedBox(width: 4),
                      LifeOsIconButton(
                        icon: LifeOsIcons.chevronRight,
                        tooltip: 'Next track',
                        size: 32,
                        iconSize: 15,
                        onPressed: controller.next,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ProgressBar(
                  value: player.progress,
                  color: track.category.color,
                  height: 3.5,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      LifeOsIcons.sliders,
                      size: 12.5,
                      color: surfaces.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${(player.volume * 100).round()}%',
                      style: LifeOsTokens.numeric(
                        color: surfaces.textMuted,
                        size: 11,
                        weight: LifeOsTokens.weightRegular,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2.5,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 5,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                        ),
                        child: Slider(
                          value: player.volume,
                          activeColor: track.category.color,
                          inactiveColor: surfaces.subtleBorder,
                          onChanged: controller.setVolume,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
