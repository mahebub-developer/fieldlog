import 'store.dart';

class SyncQueue {
  final Future<List<Visit>> Function() pending;
  final Future<void> Function(Visit) send;
  final Future<void> Function(int) acknowledge;
  SyncQueue(this.pending, this.send, this.acknowledge);

  bool _running = false;
  bool _again = false;

  // Coalesce triggers, including visits saved while an upload is in flight.
  Future<void> flush() async {
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    try {
      do {
        _again = false;
        for (final visit in await pending()) {
          try {
            await send(visit);
            await acknowledge(visit['id'] as int);
          } on Exception {
            // Leave this row pending for the next trigger. Other visits can proceed.
          }
        }
      } while (_again);
    } finally {
      _running = false;
    }
  }
}
