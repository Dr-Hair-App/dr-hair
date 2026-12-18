import 'dart:async';

/// In-app event bridge for published SDUI overlays configured with app_event.
/// Feature code can emit a stable event key without depending on home widgets.
class SduiOverlayEventBus {
  SduiOverlayEventBus._();

  static final StreamController<String> _controller =
      StreamController<String>.broadcast();

  static Stream<String> get events => _controller.stream;

  static void emit(String eventKey) {
    final normalized = eventKey.trim();
    if (RegExp(r'^[a-z][a-z0-9_.-]{1,63}$').hasMatch(normalized)) {
      _controller.add(normalized);
    }
  }
}
