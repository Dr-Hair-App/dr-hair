import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  test('downloaded referral gift Lottie parses for the Flutter hero', () async {
    final composition = await AssetLottie(
      'assets/animations/referral_gift.json',
    ).load();

    expect(composition.bounds.width, 32);
    expect(composition.bounds.height, 32);
    expect(composition.duration.inMilliseconds, 1666);
    expect(composition.layers, hasLength(1));
    expect(composition.images, isEmpty);
  });
}
