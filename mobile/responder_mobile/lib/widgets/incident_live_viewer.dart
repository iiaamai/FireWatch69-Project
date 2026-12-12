import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';

import '../constants.dart';
import '../services/http_client.dart';
import '../services/responder_api_service.dart';

typedef _Playback = ({VideoTrack? track, String message, DateTime? startedAt});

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
    startedAt: null,
  ));
  int _connectionAttempt = 0;
  bool _autoRejoinUsed = false;
  bool _sdkReconnecting = false;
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

  void _retry() => _beginJoin(false);

  void _beginJoin(bool recovering) {
    if (!mounted) return;
    final attempt = ++_connectionAttempt;
    _autoRejoinUsed = recovering;
    _sdkReconnecting = false;
    _showConnectionMessage(
      recovering ? 'Reconnecting live video.' : 'Connecting to live video.',
    );
    unawaited(_connect(attempt));
  }

  void _showConnectionMessage(String message) {
    _playback.value = (track: null, message: message, startedAt: null);
  }

  void _onTerminalDisconnect(int attempt, DisconnectReason? reason) {
    if (!_isCurrent(attempt) || reason == DisconnectReason.clientInitiated) {
      return;
    }
    final ended =
        reason == DisconnectReason.participantRemoved ||
        reason == DisconnectReason.roomDeleted;
    final canRecover =
        !ended &&
        reason != DisconnectReason.roomClosed &&
        reason != DisconnectReason.duplicateIdentity;
    if (canRecover && !_autoRejoinUsed) {
      _beginJoin(true);
      return;
    }
    _connectionAttempt++;
    _showConnectionMessage(
      ended ? 'Live video access has ended.' : 'Live video disconnected.',
    );
    unawaited(_release());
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
        ..on<TrackMutedEvent>((_) => _refreshTrack(attempt))
        ..on<TrackUnmutedEvent>((_) => _refreshTrack(attempt))
        ..on<RoomReconnectingEvent>((_) {
          if (!_isCurrent(attempt)) return;
          _sdkReconnecting = true;
          _showConnectionMessage('Reconnecting live video.');
        })
        ..on<RoomReconnectedEvent>((_) {
          if (!_isCurrent(attempt)) return;
          _sdkReconnecting = false;
          _refreshTrack(attempt);
        })
        ..on<RoomDisconnectedEvent>(
          (event) => _onTerminalDisconnect(attempt, event.reason),
        );
      await room.connect(access['url'] as String, access['token'] as String);
      _refreshTrack(attempt);
    } on ApiException catch (error) {
      if (!_isCurrent(attempt)) return;
      _showConnectionMessage(
        error.statusCode == 403
            ? 'You no longer have access to this live video.'
            : 'Live video unavailable.',
      );
      await _release();
    } catch (_) {
      if (!_isCurrent(attempt)) return;
      if (_room != null) {
        _onTerminalDisconnect(attempt, null);
      } else {
        _showConnectionMessage('Live video unavailable.');
      }
    }
  }

  void _refreshTrack(int attempt) {
    final room = _room;
    if (!_isCurrent(attempt) || room == null || _sdkReconnecting) return;
    VideoTrack? track;
    DateTime? startedAt;
    for (final participant in room.remoteParticipants.values) {
      if (!participant.identity.startsWith('reporter-')) continue;
      for (final publication in participant.videoTrackPublications) {
        final candidate = publication.track;
        if (publication.subscribed &&
            !publication.muted &&
            candidate is VideoTrack) {
          track = candidate;
          startedAt = participant.joinedAt;
          break;
        }
      }
      if (track != null) break;
    }
    _playback.value = (
      track: track,
      startedAt: startedAt,
      message: track == null
          ? "Waiting for the reporter to start live video."
          : '',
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
      builder: (_) => _FullScreenViewer(playback: _playback),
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
  const _FullScreenViewer({required this.playback});

  final ValueListenable<_Playback> playback;

  @override
  State<_FullScreenViewer> createState() => _FullScreenViewerState();
}

class _FullScreenViewerState extends State<_FullScreenViewer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(_viewerOrientations));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && widget.playback.value.startedAt != null) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _elapsedLabel(DateTime? startedAt) {
    if (startedAt == null) return '--:--';
    final seconds = DateTime.now().difference(startedAt).inSeconds;
    final elapsed = Duration(seconds: seconds < 0 ? 0 : seconds);
    final minutes = elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final remainder = elapsed.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return elapsed.inHours == 0
        ? '$minutes:$remainder'
        : '${elapsed.inHours}:$minutes:$remainder';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          _VideoSurface(playback: widget.playback),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Material(
                      color: Colors.black54,
                      shape: CircleBorder(),
                      child: BackButton(color: Fw69Colors.neutralOnDark),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Material(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: ValueListenableBuilder<_Playback>(
                            valueListenable: widget.playback,
                            builder: (context, state, _) {
                              final isLive = state.track != null;
                              return ResponderLiveStatus(
                                isLive: isLive,
                                durationLabel: _elapsedLabel(
                                  isLive ? state.startedAt : null,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ResponderLiveStatus extends StatelessWidget {
  const ResponderLiveStatus({
    super.key,
    required this.isLive,
    required this.durationLabel,
  });

  final bool isLive;
  final String durationLabel;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: Fw69Colors.neutralOnDark);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isLive) ...[const _PulsingLiveDot(), const SizedBox(width: 6)],
            Flexible(
              child: Text(
                isLive ? 'LIVE' : 'SOS live stream',
                style: style,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          durationLabel,
          semanticsLabel: isLive
              ? 'Live stream duration: $durationLabel'
              : 'Live stream not active',
          style: style,
        ),
      ],
    );
  }
}

class _PulsingLiveDot extends StatefulWidget {
  const _PulsingLiveDot();

  @override
  State<_PulsingLiveDot> createState() => _PulsingLiveDotState();
}

class _PulsingLiveDotState extends State<_PulsingLiveDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(min: 0.45, max: 1, reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      key: const ValueKey('responder-live-dot'),
      opacity: _pulse,
      child: const SizedBox.square(
        dimension: 8,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: Fw69Colors.primary,
            shape: BoxShape.circle,
          ),
        ),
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
