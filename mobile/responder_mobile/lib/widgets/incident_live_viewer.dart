import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';

import '../services/responder_api_service.dart';

class IncidentLiveViewer extends StatefulWidget {
  const IncidentLiveViewer({super.key, required this.incidentId});

  final String incidentId;

  @override
  State<IncidentLiveViewer> createState() => _IncidentLiveViewerState();
}

class _IncidentLiveViewerState extends State<IncidentLiveViewer> {
  Room? _room;
  EventsListener<RoomEvent>? _listener;
  VideoTrack? _track;
  String _message = 'Connecting to live video…';

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  @override
  void didUpdateWidget(covariant IncidentLiveViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.incidentId != widget.incidentId) {
      unawaited(_release().then((_) => _connect()));
    }
  }

  Future<void> _connect() async {
    Room? room;
    try {
      final access = await ResponderIncidentApiService().fetchLiveViewToken(widget.incidentId);
      if (!mounted) return;
      room = Room();
      _room = room;
      _listener = room.createListener()
        ..on<TrackSubscribedEvent>((_) => _refreshTrack())
        ..on<TrackUnsubscribedEvent>((_) => _refreshTrack())
        ..on<RoomDisconnectedEvent>((_) {
          if (mounted) setState(() { _track = null; _message = 'Live video disconnected. Tap Retry.'; });
        });
      await room.connect(access['url'] as String, access['token'] as String);
      if (!mounted) return;
      _refreshTrack();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Live video unavailable. Tap Retry to reconnect.');
      await _release();
    }
  }

  void _refreshTrack() {
    final room = _room;
    if (!mounted || room == null) return;
    VideoTrack? track;
    for (final participant in room.remoteParticipants.values) {
      if (!participant.identity.startsWith('reporter-')) continue;
      for (final publication in participant.videoTrackPublications) {
        if (publication.subscribed && !publication.muted && publication.track is VideoTrack) {
          track = publication.track as VideoTrack;
          break;
        }
      }
    }
    setState(() {
      _track = track;
      _message = track == null ? 'Waiting for the reporter’s camera…' : '';
    });
  }

  Future<void> _release() async {
    final room = _room;
    _room = null;
    _track = null;
    if (room == null) return;
    await _listener?.dispose();
    _listener = null;
    await room.disconnect();
    await room.dispose();
  }

  @override
  void dispose() {
    unawaited(_release());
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
                  child: _track == null
                      ? Center(child: Text(_message, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)))
                      : VideoTrackRenderer(_track!, fit: VideoViewFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Expanded(child: Text('Resident SOS live stream')),
                TextButton(onPressed: () { unawaited(_release().then((_) => _connect())); }, child: const Text('Retry')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
