import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';

import '../services/responder_api_service.dart';

typedef _Playback = ({VideoTrack? track, String message});

const _portraitOnly = [DeviceOrientation.portraitUp];
const _viewerOrientations = [
  DeviceOrientation.portraitUp,
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];

class IncidentLiveViewer extends StatefulWidget {
  const IncidentLiveViewer({super.key, required this.incidentId});

  final String incidentId;

  @override
  State<IncidentLiveViewer> createState() => _IncidentLiveViewerState();
}

class _IncidentLiveViewerState extends State<IncidentLiveViewer> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  final _playback = ValueNotifier<_Playback>((
    track: null,
    message: 'Connecting to live video.',
  ));
  int _connectionAttempt = 0;
  bool _fullScreenOpen = false;

  @override
  void initState() {
    super.initState();
    _retry();
  }

  @override
  void didUpdateWidget(covariant IncidentLiveViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.incidentId != widget.incidentId) _retry();
  }

  bool _isCurrent(int attempt) => mounted && attempt == _connectionAttempt;

  void _retry() {
    if (!mounted) return;
    final attempt = ++_connectionAttempt;
    _playback.value = (track: null, message: 'Connecting to live video.');
    unawaited(_connect(attempt));
  }

  Future<void> _connect(int attempt) async {
    try {
      await _release();
      if (!_isCurrent(attempt)) return;
      final access = await ResponderIncidentApiService().fetchLiveViewToken(
        widget.incidentId,
      );
      if (!_isCurrent(attempt)) return;
      final room = Room();
      _room = room;
      _listener = room.createListener()
        ..on<TrackSubscribedEvent>((_) => _refreshTrack(attempt))
        ..on<TrackUnsubscribedEvent>((_) => _refreshTrack(attempt))
        ..on<RoomDisconnectedEvent>((_) {
          if (_isCurrent(attempt)) {
            _playback.value = (
              track: null,
              message: 'Live video disconnected. Tap Retry.',
            );
          }
        });
      await room.connect(access['url'] as String, access['token'] as String);
      _refreshTrack(attempt);
    } catch (_) {
      if (!_isCurrent(attempt)) return;
      _playback.value = (
        track: null,
        message: 'Live video unavailable. Tap Retry to reconnect.',
      );
      await _release();
    }
  }

  void _refreshTrack(int attempt) {
    final room = _room;
    if (!_isCurrent(attempt) || room == null) return;
    VideoTrack? track;
    for (final participant in room.remoteParticipants.values) {
      if (!participant.identity.startsWith('reporter-')) continue;
      for (final publication in participant.videoTrackPublications) {
        final candidate = publication.track;
        if (publication.subscribed &&
            !publication.muted &&
            candidate is VideoTrack) {
          track = candidate;
          break;
        }
      }
      if (track != null) break;
    }
    _playback.value = (
      track: track,
      message: track == null ? "Waiting for the reporter's camera." : '',
    );
  }

  Future<void> _release() async {
    final room = _room;
    final listener = _listener;
    _room = null;
    _listener = null;
    await listener?.dispose();
    if (room == null) return;
    try {
      await room.disconnect();
    } finally {
      await room.dispose();
    }
  }

  Future<void> _openFullScreen() async {
    if (_fullScreenOpen) return;
    final navigator = Navigator.of(context);
    setState(() => _fullScreenOpen = true);
    final route = MaterialPageRoute<void>(
      builder: (_) => _FullScreenViewer(playback: _playback, onRetry: _retry),
    );
    try {
      await navigator.push(route);
      await route.completed;
    } finally {
      try {
        await SystemChrome.setPreferredOrientations(_portraitOnly);
      } finally {
        if (mounted) setState(() => _fullScreenOpen = false);
      }
    }
  }

  @override
  void dispose() {
    _connectionAttempt++;
    unawaited(_release());
    _playback.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ColoredBox(
                  color: Colors.black,
                  child: _fullScreenOpen
                      ? const SizedBox.expand()
                      : _VideoSurface(playback: _playback),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(child: Text('Resident SOS live stream')),
                IconButton(
                  onPressed: () => unawaited(_openFullScreen()),
                  tooltip: 'Expand live video',
                  icon: const Icon(Icons.fullscreen),
                ),
                TextButton(onPressed: _retry, child: const Text('Retry')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FullScreenViewer extends StatefulWidget {
  const _FullScreenViewer({required this.playback, required this.onRetry});

  final ValueListenable<_Playback> playback;
  final VoidCallback onRetry;

  @override
  State<_FullScreenViewer> createState() => _FullScreenViewerState();
}

class _FullScreenViewerState extends State<_FullScreenViewer> {
  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(_viewerOrientations));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('SOS live stream'),
        actions: [
          TextButton(onPressed: widget.onRetry, child: const Text('Retry')),
        ],
      ),
      body: SafeArea(
        child: SizedBox.expand(child: _VideoSurface(playback: widget.playback)),
      ),
    );
  }
}

class _VideoSurface extends StatelessWidget {
  const _VideoSurface({required this.playback});

  final ValueListenable<_Playback> playback;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<_Playback>(
      valueListenable: playback,
      builder: (context, state, _) {
        final track = state.track;
        if (track != null) {
          return VideoTrackRenderer(track, fit: VideoViewFit.contain);
        }
        return Center(
          child: Text(
            state.message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        );
      },
    );
  }
}
