import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lifeos_widgets.dart';
import '../../../ambient_audio/data/ambient_audio_controller.dart';
import '../../../ambient_audio/domain/audio_models.dart';
import '../../data/quran_radio_service.dart';

class QuranRadioView extends ConsumerWidget {
  const QuranRadioView({super.key});

  String _fmtDuration(Duration d) {
    final total = d.inSeconds;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    if (h > 0) {
      return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    }
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final downloadedAsync = ref.watch(quranRadioDownloadedProvider);
    final playerState = ref.watch(ambientAudioControllerProvider);
    final ctrl = ref.read(ambientAudioControllerProvider.notifier);

    return downloadedAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(LifeOsTokens.spaceLg),
        child: LoadingSkeleton(height: 180),
      ),
      error: (e, _) => Center(child: Text('Unable to scan Downloads: $e')),
      data: (items) {
        final tracks = items.map((e) => e.track).toList(growable: false);
        final activeTrack = playerState.currentTrack;
        final isRadioPlaying =
            activeTrack != null && activeTrack.isQuran && playerState.isPlaying;
        final currentInRadio = activeTrack != null &&
            tracks.any((t) => t.id == activeTrack.id);

        return ListView(
          padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
          children: [
            // ── Radio Station Deck ──────────────────────────────────────────
            ElevatedCard(
              borderColor: LifeOsTokens.accentQuran.withValues(alpha: 0.4),
              padding: const EdgeInsetsDirectional.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: LifeOsTokens.accentQuran.withValues(alpha: 0.16),
                          borderRadius: LifeOsTokens.borderRadius(
                            LifeOsTokens.radiusMd,
                          ),
                        ),
                        child: const Icon(
                          LifeOsIcons.quran,
                          color: LifeOsTokens.accentQuran,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'QURAN RADIO · LOCAL STATION',
                                  style: LifeOsTokens.sectionOverline(
                                    color: LifeOsTokens.accentQuran,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (isRadioPlaying)
                                  const StatusBadge(
                                    label: 'ON AIR',
                                    color: LifeOsTokens.accentQuran,
                                  ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              currentInRadio
                                  ? activeTrack.title
                                  : 'Continuous Quran Recitation',
                              style: LifeOsTokens.heading2(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            Text(
                              currentInRadio
                                  ? activeTrack.artistOrReciter
                                  : '${tracks.length} downloaded recitations ready from ~/Downloads',
                              style: LifeOsTokens.bodySmall(
                                color: surfaces.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (tracks.isNotEmpty)
                        PrimaryButton(
                          onPressed: () {
                            if (currentInRadio) {
                              ctrl.togglePlayPause();
                            } else {
                              if (playerState.repeatMode == AudioRepeatMode.off) {
                                ctrl.cycleRepeatMode();
                              }
                              ctrl.playTrack(tracks.first, queue: tracks);
                            }
                          },
                          icon: isRadioPlaying
                              ? LifeOsIcons.pause
                              : LifeOsIcons.play,
                          child: Text(
                            isRadioPlaying
                                ? 'Pause Radio'
                                : (currentInRadio ? 'Resume' : 'Start Radio'),
                          ),
                        ),
                    ],
                  ),
                  if (currentInRadio) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Text(
                          _fmtDuration(playerState.position),
                          style: LifeOsTokens.numeric(color: surfaces.textMuted),
                        ),
                        Expanded(
                          child: Slider(
                            value: playerState.duration.inSeconds > 0
                                ? (playerState.position.inSeconds /
                                        playerState.duration.inSeconds)
                                    .clamp(0.0, 1.0)
                                : 0.0,
                            onChanged: (v) {
                              if (playerState.duration.inSeconds > 0) {
                                ctrl.seek(
                                  Duration(
                                    seconds:
                                        (v * playerState.duration.inSeconds)
                                            .round(),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        Text(
                          _fmtDuration(playerState.duration),
                          style: LifeOsTokens.numeric(color: surfaces.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SecondaryButton(
                          onPressed: ctrl.previous,
                          icon: LifeOsIcons.chevronLeft,
                          child: const Text('Prev'),
                        ),
                        SecondaryButton(
                          onPressed: ctrl.next,
                          icon: LifeOsIcons.chevronRight,
                          child: const Text('Next'),
                        ),
                        FilterChip(
                          label: Text(
                            playerState.shuffle ? 'Shuffle: On' : 'Shuffle: Off',
                          ),
                          selected: playerState.shuffle,
                          onSelected: (_) => ctrl.toggleShuffle(),
                        ),
                        ActionChip(
                          label: Text('Loop: ${playerState.repeatMode.label}'),
                          onPressed: ctrl.cycleRepeatMode,
                        ),
                        PopupMenuButton<int>(
                          tooltip: 'Sleep Timer',
                          onSelected: ctrl.setSleepTimer,
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 0,
                              child: Text('Sleep timer: Off'),
                            ),
                            PopupMenuItem(
                              value: 15,
                              child: Text('Sleep in 15 min'),
                            ),
                            PopupMenuItem(
                              value: 30,
                              child: Text('Sleep in 30 min'),
                            ),
                            PopupMenuItem(
                              value: 60,
                              child: Text('Sleep in 60 min'),
                            ),
                          ],
                          child: Chip(
                            avatar: const Icon(LifeOsIcons.moon, size: 14),
                            label: Text(
                              playerState.sleepTimerEndsAt == null
                                  ? 'Sleep Timer'
                                  : 'Sleep: ${playerState.sleepTimerEndsAt!.difference(DateTime.now()).inMinutes.clamp(1, 999)}m',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (playerState.errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      playerState.errorMessage!,
                      style: LifeOsTokens.bodySmall(color: LifeOsTokens.error),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Downloaded Quran Recitations (${items.length})',
                  style: LifeOsTokens.heading3(
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                SecondaryButton(
                  onPressed: () => ref.invalidate(quranRadioDownloadedProvider),
                  icon: LifeOsIcons.refresh,
                  child: const Text('Rescan Downloads'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              const ElevatedCard(
                padding: EdgeInsetsDirectional.all(LifeOsTokens.spaceXl),
                child: EmptyState(
                  icon: LifeOsIcons.quran,
                  title: 'No downloaded Quran audio found',
                  subtitle:
                      'Place Quran MP3/M4A/OGG files in ~/Downloads or ~/Documents/lifeos_audio/quran/ and tap Rescan Downloads.',
                ),
              )
            else
              for (var i = 0; i < items.length; i++) ...[
                Builder(
                  builder: (context) {
                    final item = items[i];
                    final track = item.track;
                    final isCurrent = activeTrack?.id == track.id;
                    final sizeMb =
                        (item.fileSizeBytes / (1024 * 1024)).toStringAsFixed(1);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: ElevatedCard(
                        borderColor: isCurrent
                            ? LifeOsTokens.accentQuran.withValues(alpha: 0.5)
                            : surfaces.subtleBorder,
                        onTap: () {
                          if (isCurrent) {
                            ctrl.togglePlayPause();
                          } else {
                            ctrl.playTrack(track, queue: tracks);
                          }
                        },
                        padding: const EdgeInsetsDirectional.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: (isCurrent
                                        ? LifeOsTokens.accentQuran
                                        : surfaces.accentPrimary)
                                    .withValues(alpha: 0.14),
                                borderRadius: LifeOsTokens.borderRadius(
                                  LifeOsTokens.radiusSm,
                                ),
                              ),
                              child: Icon(
                                isCurrent && playerState.isPlaying
                                    ? LifeOsIcons.pause
                                    : LifeOsIcons.play,
                                size: 18,
                                color: isCurrent
                                    ? LifeOsTokens.accentQuran
                                    : surfaces.accentPrimary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    track.title,
                                    style: LifeOsTokens.heading3(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${track.artistOrReciter} · $sizeMb MB',
                                    style: LifeOsTokens.bodySmall(
                                      color: surfaces.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (track.surahNumber != null)
                              StatusBadge(
                                label: 'Surah ${track.surahNumber}',
                                color: LifeOsTokens.accentQuran,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
          ],
        );
      },
    );
  }
}
