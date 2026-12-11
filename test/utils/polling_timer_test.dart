import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roost_app/utils/polling_timer.dart';

void main() {
  const interval = Duration(seconds: 5);

  testWidgets('ticks once per interval while the app is in the foreground', (tester) async {
    var ticks = 0;
    final timer = PollingTimer(interval: interval, onTick: () => ticks++)..start();

    expect(ticks, 0, reason: 'starting does not tick; the screen loads its own first data');
    await tester.pump(interval * 3);

    expect(ticks, 3);

    timer.stop();
  });

  testWidgets('stops while the app is backgrounded and catches up once on return', (tester) async {
    var ticks = 0;
    final timer = PollingTimer(interval: interval, onTick: () => ticks++)..start();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(interval * 6);
    expect(ticks, 0);
    expect(timer.isRunning, isFalse);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(ticks, 1, reason: 'one immediate catch-up tick on return');
    await tester.pump(interval);
    expect(ticks, 2);

    timer.stop();
  });

  testWidgets('a brief inactive state does not pause polling', (tester) async {
    var ticks = 0;
    final timer = PollingTimer(interval: interval, onTick: () => ticks++)..start();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(interval);

    expect(ticks, 1);

    timer.stop();
  });

  testWidgets('does not poll while canRun is false, and resumes when it turns true', (tester) async {
    var ticks = 0;
    final visible = ValueNotifier<bool>(false);
    final timer = PollingTimer(
      interval: interval,
      onTick: () => ticks++,
      canRun: () => visible.value,
      recheckOn: visible,
    )..start();

    await tester.pump(interval * 4);
    expect(ticks, 0);

    visible.value = true;
    expect(ticks, 1, reason: 'catches up straight away when it becomes visible');
    await tester.pump(interval);
    expect(ticks, 2);

    visible.value = false;
    await tester.pump(interval * 4);
    expect(ticks, 2);

    timer.stop();
  });

  testWidgets('does not catch up when it never paused', (tester) async {
    var ticks = 0;
    final timer = PollingTimer(interval: interval, onTick: () => ticks++)..start();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    expect(ticks, 0);

    timer.stop();
  });

  testWidgets('stop cancels the timer and ignores later lifecycle changes', (tester) async {
    var ticks = 0;
    final timer = PollingTimer(interval: interval, onTick: () => ticks++)..start();

    timer.stop();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(interval * 3);

    expect(ticks, 0);
    expect(timer.isRunning, isFalse);
  });
}
