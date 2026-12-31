import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/lifeos_widgets.dart';
import '../data/ambient_audio_controller.dart';
import '../domain/audio_models.dart';
import 'ambient_full_player_screen.dart';

/// Complete Offline Ambient Audio Library, Favorites, History & Preferences.
class AmbientAudioScreen extends ConsumerStatefulWidget {
  const AmbientAudioScreen({super.key});

  @override
  ConsumerState<AmbientAudioScreen> createState() => _AmbientAudioScreenState();
}

class _AmbientAudioScreenState extends ConsumerState<AmbientAudioScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  AudioCategory? _selectedCategory;
  String? _quranReciterFilter;
  String? _quranCollectionFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.watch(ambientAudioControllerProvider);
    final catalog = ref.watch(audioCatalogProvider);

    return DefaultTabController(
      length: 4,
      child: Align(
        alignment: AlignmentDirectional.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LifeOsTokens.maxContentWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceLg,
                  LifeOsTokens.spaceSm,
                ),
                child: Wrap(
                  spacing: LifeOsTokens.spaceMd,
                  runSpacing: LifeOsTokens.spaceSm,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LifeOsIcons.sparkles,
                              size: 13,
                              color: LifeOsTokens.secondary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'OFFLINE AUDIO LIBRARY',
                              style: LifeOsTokens.sectionOverline(
                                color: LifeOsTokens.secondary,
                                size: 10,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ambient Audio',
                          style: LifeOsTokens.displayLarge(
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          '${catalog.where((t) => t.hasPlayableSource).length} offline ready · '
                          '${catalog.where((t) => t.availability == AudioAvailability.offlinePending).length} pending license · '
                          'Independent of Study Timer',
                          style: LifeOsTokens.bodySmall(
                            color: LifeOsSurfaceColors.of(context).textMuted,
                          ),
                        ),
                      ],
                    ),
                    if (player.hasTrack)
                      PrimaryButton(
                        icon: LifeOsIcons.play,
                        color: player.currentTrack!.category.color,
                        foregroundColor: LifeOsTokens.bgPrimary,
                        onPressed: () => showAmbientFullPlayerSheet(context),
                        child: const Text('Now playing'),
                      ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  horizontal: LifeOsTokens.spaceLg,
                ),
                child: TabBar(
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  tabs: [
                    Tab(text: 'Browse'),
                    Tab(text: 'Favorites'),
                    Tab(text: 'History'),
                    Tab(text: 'Settings'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _buildBrowseTab(context),
                    _FavoritesTab(),
                    _HistoryTab(),
                    _SettingsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBrowseTab(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final catalog = ref.watch(audioCatalogProvider);
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);
    final favorites =
        ref.watch(audioFavoritesProvider).value ?? const <String>{};

    final q = _query.trim().toLowerCase();
    final filtered = catalog.where((t) {
      if (_selectedCategory != null && t.category != _selectedCategory) {
        return false;
      }
      if (_selectedCategory == AudioCategory.quran) {
        if (_quranReciterFilter != null &&
            t.artistOrReciter != _quranReciterFilter) {
          return false;
        }
        if (_quranCollectionFilter != null &&
            t.collection != _quranCollectionFilter) {
          return false;
        }
      }
      if (q.isNotEmpty) {
        final hay =
            '${t.title} ${t.artistOrReciter} ${t.surahName ?? ''} ${t.tags.join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList(growable: false);

    final quranTracks =
        catalog.where((t) => t.category == AudioCategory.quran).toList();
    final reciters = {for (final t in quranTracks) t.artistOrReciter}.toList();
    final collections = {
      for (final t in quranTracks)
        if (t.collection != null) t.collection!,
    }.toList();

    return ListView(
      padding: const EdgeInsetsDirectional.all(LifeOsTokens.spaceLg),
      children: [
        if (player.errorMessage != null) ...[
          ElevatedCard(
            borderColor: LifeOsTokens.error.withValues(alpha: 0.4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  LifeOsIcons.alertCircle,
                  size: 16,
                  color: LifeOsTokens.error,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    player.errorMessage!,
                    style: LifeOsTokens.bodySmall(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                LifeOsIconButton(
                  icon: LifeOsIcons.close,
                  tooltip: 'Dismiss',
                  size: 26,
                  iconSize: 13,
                  onPressed: controller.dismissError,
                ),
              ],
            ),
          ),
          const SizedBox(height: LifeOsTokens.spaceMd),
        ],

        // Category Cards
        Wrap(
          spacing: LifeOsTokens.spaceSm,
          runSpacing: LifeOsTokens.spaceSm,
          children: [
            for (final cat in AudioCategory.values)
              SizedBox(
                width: 240,
                child: ElevatedCard(
                  onTap: () => setState(() {
                    _selectedCategory = _selectedCategory == cat ? null : cat;
                  }),
                  borderColor: _selectedCategory == cat
                      ? cat.color.withValues(alpha: 0.6)
                      : surfaces.subtleBorder,
                  color: _selectedCategory == cat
                      ? cat.color.withValues(alpha: 0.1)
                      : surfaces.cardBackground,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(cat.icon, size: 18, color: cat.color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              cat.label,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text(
                              '${catalog.where((t) => t.category == cat).length} tracks',
                              style: LifeOsTokens.caption(
                                color: surfaces.textMuted,
                                size: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Search
        SearchField(
          controller: _searchCtrl,
          hintText: 'Search tracks, reciters, surahs, tags...',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),

        // Quran organizer filters (Reciter / Collection / Surah ordering)
        if (_selectedCategory == AudioCategory.quran &&
            quranTracks.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DropdownButton<String?>(
                value: _quranReciterFilter,
                hint: const Text('All reciters'),
                underline: const SizedBox.shrink(),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All reciters'),
                  ),
                  for (final r in reciters)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: (v) => setState(() => _quranReciterFilter = v),
              ),
              if (collections.isNotEmpty)
                DropdownButton<String?>(
                  value: _quranCollectionFilter,
                  hint: const Text('All collections'),
                  underline: const SizedBox.shrink(),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All collections'),
                    ),
                    for (final c in collections)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) => setState(() => _quranCollectionFilter = v),
                ),
            ],
          ),
          const SizedBox(height: LifeOsTokens.spaceSm),
        ],

        if (filtered.isEmpty)
          ElevatedCard(
            padding: const EdgeInsets.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: _selectedCategory == AudioCategory.quran
                  ? LifeOsIcons.quran
                  : LifeOsIcons.search,
              iconColor: _selectedCategory?.color ?? LifeOsTokens.secondary,
              title: _selectedCategory == AudioCategory.quran
                  ? 'No Quran recordings bundled yet'
                  : 'No matching audio tracks',
              subtitle: _selectedCategory == AudioCategory.quran
                  ? 'No Quran audio is pre-bundled until redistribution rights are verified. Drop licensed recordings into assets/audio/quran/ and register metadata in BundledAudioCatalog. See assets/audio/quran/README.md.'
                  : 'Try another search term or clear the category filter.',
            ),
          )
        else
          ElevatedCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < filtered.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                  _TrackRow(
                    track: filtered[i],
                    isCurrent: player.currentTrack?.id == filtered[i].id,
                    isPlaying: player.isPlaying &&
                        player.currentTrack?.id == filtered[i].id,
                    isFavorite: favorites.contains(filtered[i].id),
                    onPlay: () {
                      final t = filtered[i];
                      if (t.availability == AudioAvailability.offlinePending) {
                        _showOfflinePendingDialog(context, t);
                        return;
                      }
                      if (player.currentTrack?.id == t.id) {
                        controller.togglePlayPause();
                      } else {
                        final playableQueue = filtered
                            .where((item) => item.hasPlayableSource)
                            .toList(growable: false);
                        controller.playTrack(t, queue: playableQueue);
                      }
                    },
                    onToggleFav: () => ref
                        .read(ambientAudioRepositoryProvider)
                        .toggleFavorite(
                          trackId: filtered[i].id,
                          nowUtc: DateTime.now().toUtc(),
                        ),
                    onAddQueue: () => controller.addToQueue(filtered[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
  Future<void> _showOfflinePendingDialog(
    BuildContext context,
    AudioTrack track,
  ) {
    final rel = track.assetPath?.replaceFirst('assets/audio/', '') ?? '';
    return showDialog<void>(
      context: context,
      builder: (ctx) => CustomDialog(
        title: track.arabicTitle != null
            ? '${track.title} · ${track.arabicTitle}'
            : track.title,
        subtitle: '${track.artistOrReciter} · Offline pending',
        icon: LifeOsIcons.quran,
        maxWidth: 480,
        actions: [
          PrimaryButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Got it'),
          ),
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This recitation is intentionally NOT bundled in the open-source repository because no formal redistribution license deed from the rights holder could be verified.',
            ),
            const SizedBox(height: 12),
            Text(
              'To play your own legally authorized complete recording offline on Linux (no rebuild required), place it at:',
              style: LifeOsTokens.bodySmall(
                color: Theme.of(ctx).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: LifeOsSurfaceColors.of(ctx).canvasBackground,
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                border: Border.all(
                  color: LifeOsSurfaceColors.of(ctx).subtleBorder,
                ),
              ),
              child: SelectableText(
                '~/Documents/lifeos_audio/$rel',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  color: LifeOsTokens.highlightCyan,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'See docs/AUDIO_LICENSES.md and assets/audio/quran/yasser_al_dosari/README.md for details.',
              style: LifeOsTokens.caption(
                color: LifeOsSurfaceColors.of(ctx).textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FavoritesTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final favIds = ref.watch(audioFavoritesProvider).value ?? const <String>{};
    final catalog = ref.watch(audioCatalogProvider);
    final favTracks =
        catalog.where((t) => favIds.contains(t.id)).toList(growable: false);
    final player = ref.watch(ambientAudioControllerProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);

    if (favTracks.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(LifeOsTokens.spaceLg),
        child: ElevatedCard(
          padding: EdgeInsets.all(LifeOsTokens.spaceXl),
          child: EmptyState(
            icon: LifeOsIcons.heart,
            iconColor: LifeOsTokens.error,
            title: 'No favorite tracks yet',
            subtitle: 'Tap the heart icon on any track to pin it here.',
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(LifeOsTokens.spaceLg),
      children: [
        ElevatedCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < favTracks.length; i++) ...[
                if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                _TrackRow(
                  track: favTracks[i],
                  isCurrent: player.currentTrack?.id == favTracks[i].id,
                  isPlaying: player.isPlaying &&
                      player.currentTrack?.id == favTracks[i].id,
                  isFavorite: true,
                  onPlay: () =>
                      controller.playTrack(favTracks[i], queue: favTracks),
                  onToggleFav: () => ref
                      .read(ambientAudioRepositoryProvider)
                      .toggleFavorite(
                        trackId: favTracks[i].id,
                        nowUtc: DateTime.now().toUtc(),
                      ),
                  onAddQueue: () => controller.addToQueue(favTracks[i]),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final history = ref.watch(audioHistoryProvider).value ?? const [];
    final catalog = ref.watch(audioCatalogProvider);
    final byId = {for (final t in catalog) t.id: t};
    final fmt = DateFormat('MMM d · HH:mm');

    return ListView(
      padding: const EdgeInsets.all(LifeOsTokens.spaceLg),
      children: [
        if (history.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: GhostButton(
              icon: LifeOsIcons.delete,
              color: LifeOsTokens.error,
              onPressed: () => ref
                  .read(ambientAudioRepositoryProvider)
                  .clearHistory(nowUtc: DateTime.now().toUtc()),
              child: const Text('Clear history'),
            ),
          ),
        if (history.isEmpty)
          const ElevatedCard(
            padding: EdgeInsets.all(LifeOsTokens.spaceXl),
            child: EmptyState(
              icon: LifeOsIcons.history,
              title: 'No playback history yet',
              subtitle: 'Recently played tracks will appear here automatically.',
            ),
          )
        else
          ElevatedCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < history.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: surfaces.subtleBorder),
                  ListTile(
                    leading: Icon(
                      history[i].category.icon,
                      size: 16,
                      color: history[i].category.color,
                    ),
                    title: Text(
                      history[i].title,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    subtitle: Text(
                      '${history[i].artistOrReciter} · ${fmt.format(history[i].playedAt.toLocal())}',
                      style: LifeOsTokens.caption(color: surfaces.textMuted),
                    ),
                    onTap: () {
                      final match = byId[history[i].trackId];
                      if (match != null) {
                        ref
                            .read(ambientAudioControllerProvider.notifier)
                            .playTrack(match);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _SettingsTab extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final prefs = ref.watch(audioPreferencesStreamProvider).value ??
        const AudioPreferencesItem(id: 'audio_preferences_default');
    final player = ref.watch(ambientAudioControllerProvider);
    final repo = ref.read(ambientAudioRepositoryProvider);
    final controller = ref.read(ambientAudioControllerProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(LifeOsTokens.spaceLg),
      children: [
        DashboardCard(
          title: 'Playback Preferences',
          subtitle: 'Persisted locally in SQLite',
          icon: LifeOsIcons.sliders,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Default volume (${(prefs.defaultVolume * 100).round()}%)',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Expanded(
                    child: Slider(
                      value: prefs.defaultVolume,
                      activeColor: LifeOsTokens.highlightCyan,
                      onChanged: controller.setVolume,
                    ),
                  ),
                ],
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Autoplay next track'),
                value: prefs.autoplay,
                onChanged: (v) => repo.savePreferences(
                  autoplay: v,
                  nowUtc: DateTime.now().toUtc(),
                ),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Shuffle playback'),
                value: prefs.shuffleEnabled,
                onChanged: (_) => controller.toggleShuffle(),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Repeat mode'),
                trailing: DropdownButton<AudioRepeatMode>(
                  value: prefs.repeatMode,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final m in AudioRepeatMode.values)
                      DropdownMenuItem(value: m, child: Text(m.label)),
                  ],
                  onChanged: (m) {
                    if (m != null) {
                      repo.savePreferences(
                        repeatMode: m,
                        nowUtc: DateTime.now().toUtc(),
                      );
                    }
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Preferred category'),
                trailing: DropdownButton<AudioCategory>(
                  value: prefs.preferredCategory,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final c in AudioCategory.values)
                      DropdownMenuItem(value: c, child: Text(c.label)),
                  ],
                  onChanged: (c) {
                    if (c != null) {
                      repo.savePreferences(
                        preferredCategory: c,
                        nowUtc: DateTime.now().toUtc(),
                      );
                    }
                  },
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Sleep timer'),
                trailing: DropdownButton<int>(
                  value: const [0, 15, 30, 45, 60, 90]
                          .contains(prefs.sleepTimerMinutes)
                      ? prefs.sleepTimerMinutes
                      : 0,
                  underline: const SizedBox.shrink(),
                  items: const [
                    DropdownMenuItem(value: 0, child: Text('Off')),
                    DropdownMenuItem(value: 15, child: Text('15 min')),
                    DropdownMenuItem(value: 30, child: Text('30 min')),
                    DropdownMenuItem(value: 45, child: Text('45 min')),
                    DropdownMenuItem(value: 60, child: Text('60 min')),
                    DropdownMenuItem(value: 90, child: Text('90 min')),
                  ],
                  onChanged: (m) {
                    if (m != null) controller.setSleepTimer(m);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: LifeOsTokens.spaceMd),
        DashboardCard(
          title: 'Engine & Licenses',
          subtitle: player.backendNote ?? 'Local offline audio engine',
          icon: LifeOsIcons.shieldCheck,
          iconColor: LifeOsTokens.success,
          child: Text(
            'Bundled Lo-fi & Nature audio are CC0 1.0 Public Domain. '
            'Full attribution lives in assets/audio/licenses/AUDIO_LICENSES.md. '
            'Quran recitations remain unbundled until verified redistributable recordings are added.',
            style: LifeOsTokens.bodySmall(color: surfaces.textMuted),
          ),
        ),
      ],
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.track,
    required this.isCurrent,
    required this.isPlaying,
    required this.isFavorite,
    required this.onPlay,
    required this.onToggleFav,
    required this.onAddQueue,
  });

  final AudioTrack track;
  final bool isCurrent;
  final bool isPlaying;
  final bool isFavorite;
  final VoidCallback onPlay;
  final VoidCallback onToggleFav;
  final VoidCallback onAddQueue;

  @override
  Widget build(BuildContext context) {
    final surfaces = LifeOsSurfaceColors.of(context);
    final accent = track.category.color;
    return InkWell(
      onTap: onPlay,
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 14,
          vertical: 11,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isCurrent
                    ? accent.withValues(alpha: 0.2)
                    : surfaces.canvasBackground,
                borderRadius: LifeOsTokens.borderRadius(LifeOsTokens.radiusSm),
                border: Border.all(
                  color: isCurrent
                      ? accent.withValues(alpha: 0.5)
                      : surfaces.subtleBorder,
                ),
              ),
              child: Icon(
                isPlaying ? LifeOsIcons.pause : LifeOsIcons.play,
                size: 15,
                color: isCurrent ? accent : surfaces.textMuted,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          track.isQuran && track.surahName != null
                              ? '${track.surahNumber != null ? '${track.surahNumber}. ' : ''}Surah ${track.surahName}'
                                  '${track.arabicTitle != null ? ' · ${track.arabicTitle}' : ''}'
                              : track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: isCurrent ? accent : null,
                              ),
                        ),
                      ),
                      if (track.availability ==
                          AudioAvailability.offlinePending) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: LifeOsTokens.warning.withValues(alpha: 0.14),
                            borderRadius: LifeOsTokens.borderRadius(
                              LifeOsTokens.radiusXs,
                            ),
                            border: Border.all(
                              color: LifeOsTokens.warning.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Text(
                            'Offline pending',
                            style: LifeOsTokens.caption(
                              color: LifeOsTokens.warning,
                              size: 9.5,
                              weight: LifeOsTokens.weightMedium,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    '${track.artistOrReciter}'
                    '${track.subtitle != null ? ' · ${track.subtitle}' : ''}'
                    ' · ${track.licenseLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: LifeOsTokens.caption(
                      color: surfaces.textMuted,
                      size: 11,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              track.availability == AudioAvailability.offlinePending
                  ? 'Pending'
                  : (track.isLoopingAmbience
                      ? 'Loop'
                      : formatAudioDuration(
                          Duration(seconds: track.durationSeconds),
                        )),
              style: LifeOsTokens.numeric(
                color: track.availability == AudioAvailability.offlinePending
                    ? LifeOsTokens.warning
                    : surfaces.textMuted,
                size: 11.5,
                weight: LifeOsTokens.weightRegular,
              ),
            ),
            const SizedBox(width: 6),
            LifeOsIconButton(
              icon: LifeOsIcons.add,
              tooltip: 'Add to queue',
              size: 28,
              iconSize: 13.5,
              onPressed: onAddQueue,
            ),
            LifeOsIconButton(
              icon: LifeOsIcons.heart,
              tooltip: isFavorite ? 'Unfavorite' : 'Favorite',
              size: 28,
              iconSize: 13.5,
              color: isFavorite ? LifeOsTokens.error : surfaces.textMuted,
              onPressed: onToggleFav,
            ),
          ],
        ),
      ),
    );
  }
}
