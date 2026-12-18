import 'package:dr_hair/core/utils/sdui_overlay_event_bus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('emits valid named events and ignores malformed event keys', () async {
    final observed = <String>[];
    final subscription = SduiOverlayEventBus.events.listen(observed.add);
    SduiOverlayEventBus.emit('assessment.completed');
    SduiOverlayEventBus.emit('Bad event');
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();

    expect(observed, ['assessment.completed']);
  });
}
