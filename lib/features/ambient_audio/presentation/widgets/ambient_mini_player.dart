import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../data/ambient_audio_controller.dart';
import '../../domain/audio_models.dart';
import '../ambient_full_player_screen.dart';

/// Persistent global Ambient Audio mini-player shared across all modules.
class AmbientMiniPlayer extends ConsumerWidget {
  const AmbientMiniPlayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);
    final track = player.currentTrack;

    if (track == null ||
        (player.status == AudioPlaybackStatus.idle &&
            player.position == Duration.zero)) {
      return const SizedBox.shrink();
    }

    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = track.category.color;
    final subtitle = track.isQuran && track.surahName != null
        ? 'Surah ${track.surahName} · ${track.artistOrReciter}'
        : '${track.category.label} · ${track.artistOrReciter}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => showAmbientFullPlayerSheet(context),
        child: Container(
          decoration: BoxDecoration(
            color: surfaces.cardElevated.withValues(alpha: 0.96),
            border: Border(
              top: BorderSide(color: surfaces.subtleBorder, width: 1),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Ultra-thin live progress indicator along top edge
              SizedBox(
                height: 2,
                width: double.infinity,
                child: LinearProgressIndicator(
                  value: player.progress,
                  backgroundColor: surfaces.subtleBorder,
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.16),
                        borderRadius:
                            LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                        border: Border.all(
                          color: accent.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Icon(
                        track.category.icon,
                        size: 16,
                        color: accent,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            track.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontSize: 13),
                          ),
                          Text(
                            player.status == AudioPlaybackStatus.error
                                ? (player.errorMessage ?? 'Playback error')
                                : subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: LifeOsTokens.caption(
                              color: player.status == AudioPlaybackStatus.error
                                  ? LifeOsTokens.error
                                  : surfaces.textMuted,
                              size: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatAudioDuration(player.position),
                      style: LifeOsTokens.numeric(
                        color: surfaces.textMuted,
                        size: 11,
                        weight: LifeOsTokens.weightRegular,
                      ),
                    ),
                    const SizedBox(width: 6),
                    LifeOsIconButton(
                      icon: player.isPlaying
                          ? LifeOsIcons.pause
                          : LifeOsIcons.play,
                      tooltip: player.isPlaying ? 'Pause' : 'Play',
                      size: 32,
                      iconSize: 15,
                      color: accent,
                      onPressed: controller.togglePlayPause,
                    ),
                    LifeOsIconButton(
                      icon: LifeOsIcons.chevronRight,
                      tooltip: 'Next track',
                      size: 30,
                      iconSize: 15,
                      onPressed: controller.next,
                    ),
                    LifeOsIconButton(
                      icon: LifeOsIcons.close,
                      tooltip: 'Stop player',
                      size: 28,
                      iconSize: 13.5,
                      onPressed: controller.stop,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
