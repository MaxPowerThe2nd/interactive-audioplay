import 'dart:async';
import '../models/timeline_event.dart';

typedef TimelineEventCallback = Future<void> Function(TimelineEvent event);
typedef IntroCompleteCallback = void Function();

enum TimelineEventStatus { playing, finished }

class IntroTimeline {
  final List<TimelineEvent> events;
  TimelineEventCallback? onEvent;
  IntroCompleteCallback? onIntroComplete;

  final Map<String, TimelineEventStatus> _audioStatuses = {};
  final Map<String, List<TimelineEvent>> _pendingAfter = {};
  final Map<TimelineEvent, Timer> _timers = {};
  final Set<TimelineEvent> _triggered = {};
  bool _started = false;
  bool _completed = false;

  IntroTimeline({
    required this.events,
    this.onEvent,
    this.onIntroComplete,
  });

  void start() {
    if (_started) return;
    _started = true;

    for (final event in events) {
      if (event.isTimeBased) {
        _scheduleEvent(event, Duration(seconds: event.at as int));
      } else if (event.isAfterBased) {
        final dependency = event.afterResponseId;
        if (dependency != null) {
          _pendingAfter.putIfAbsent(dependency, () => []).add(event);
          if (_audioStatuses[dependency] == TimelineEventStatus.finished) {
            _triggerEvent(event);
          }
        }
      }
    }

    _checkIntroComplete();
  }

  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }

  void markAudioFinished(String responseId) {
    _audioStatuses[responseId] = TimelineEventStatus.finished;
    final pending = _pendingAfter.remove(responseId);
    if (pending != null) {
      for (final event in pending) {
        _triggerEvent(event);
      }
    }
    _checkIntroComplete();
  }

  void _scheduleEvent(TimelineEvent event, Duration delay) {
    if (_triggered.contains(event)) return;

    final timer = Timer(delay, () {
      _triggerEvent(event);
    });

    _timers[event]?.cancel();
    _timers[event] = timer;
  }

  void _triggerEvent(TimelineEvent event) {
    if (_triggered.contains(event)) return;
    _triggered.add(event);
    _timers.remove(event)?.cancel();

    if (event.responseId != null) {
      _audioStatuses[event.responseId!] = TimelineEventStatus.playing;
    }

    if (onEvent != null) {
      onEvent!(event);
    }
  }

  void _checkIntroComplete() {
    if (_completed) return;

    final layer3Events = events.where((e) => e.layer == 3 && e.action == 'play');
    if (layer3Events.isEmpty) {
      _completeIntro();
      return;
    }

    final allFinished = layer3Events.every((e) {
      final responseId = e.responseId;
      return responseId != null &&
          _audioStatuses[responseId] == TimelineEventStatus.finished;
    });

    if (allFinished) {
      _completeIntro();
    }
  }

  void _completeIntro() {
    if (_completed) return;
    _completed = true;
    onIntroComplete?.call();
  }
}
