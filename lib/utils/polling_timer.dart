import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Calls [onTick] every [interval], but only while polling is worth doing:
/// the app is in the foreground and, if [canRun] is given, it returns true.
///
/// Polling a backgrounded app, or a screen nobody is looking at, costs
/// battery, data and server load for updates no one sees. When polling
/// starts again after a pause, [onTick] runs once straight away so the
/// screen catches up without waiting a full interval.
///
/// Call [start] once and [stop] from `dispose`. [canRun] is re-checked
/// whenever [recheckOn] notifies, for example when the selected tab changes.
class PollingTimer with WidgetsBindingObserver {
  PollingTimer({
    required this.interval,
    required this.onTick,
    this.canRun,
    this.recheckOn,
  });

  final Duration interval;
  final VoidCallback onTick;
  final bool Function()? canRun;
  final Listenable? recheckOn;

  Timer? _timer;
  bool _started = false;
  bool _foreground = true;
  bool _hasPaused = false;

  /// True while ticks are being delivered.
  bool get isRunning => _timer != null;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    recheckOn?.addListener(_sync);
    _sync();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    recheckOn?.removeListener(_sync);
    _timer?.cancel();
    _timer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive is brief (a permission dialog, the notification shade), so
    // polling carries on; paused, hidden and detached mean nobody is looking.
    _foreground = state == AppLifecycleState.resumed || state == AppLifecycleState.inactive;
    _sync();
  }

  bool get _shouldRun => _started && _foreground && (canRun?.call() ?? true);

  void _sync() {
    if (_shouldRun) {
      if (_timer != null) return;
      _timer = Timer.periodic(interval, (_) => onTick());
      if (_hasPaused) onTick();
      _hasPaused = false;
    } else {
      // Anything that held polling back, including a page that started out
      // hidden, earns one catch-up tick when polling is allowed again.
      _hasPaused = _started;
      _timer?.cancel();
      _timer = null;
    }
  }
}
