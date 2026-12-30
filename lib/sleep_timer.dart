import 'dart:async';

import 'package:flutter/foundation.dart';

import 'playback_session.dart';

class SleepTimer extends ChangeNotifier {
  SleepTimer._();
  static final instance = SleepTimer._();
  Timer? _timer;
  DateTime? _deadline;
  int _minutes = 0;
  bool _episodeEnd = false;

  DateTime? get deadline => _deadline;
  int get minutes => _minutes;
  bool get active => _deadline != null;
  bool get episodeEnd => _episodeEnd;

  void setMinutes(int minutes) {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
    _minutes = 0;
    _episodeEnd = false;
    if (minutes > 0) {
      _minutes = minutes;
      final delay = Duration(minutes: minutes);
      _deadline = DateTime.now().add(delay);
      _timer = Timer(delay, () {
        _timer = null;
        _deadline = null;
        _minutes = 0;
        PlaybackSession.stopPlaybackForTimer();
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void setEpisodeEnd() {
    _timer?.cancel();
    _timer = null;
    _deadline = null;
    _minutes = 0;
    _episodeEnd = true;
    notifyListeners();
  }

  void cancel() => setMinutes(0);
}
