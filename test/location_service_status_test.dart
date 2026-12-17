import 'package:baraka30/services/location_service_status.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('baraka30/location');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'Android checks only the system switch and handles a missing answer',
    () async {
      for (final state in [true, false, null]) {
        messenger.setMockMethodCallHandler(channel, (call) async {
          expect(call.method, 'enabled');
          expect(call.arguments, isNull);
          return state;
        });
        expect(await androidLocationEnabled(), state ?? false);
      }
    },
  );

  test(
    'An unavailable switch returns a catchable error and a retry works',
    () async {
      var attempts = 0;
      messenger.setMockMethodCallHandler(channel, (_) async {
        if (++attempts == 1) throw PlatformException(code: 'unavailable');
        return true;
      });
      await expectLater(
        androidLocationEnabled(),
        throwsA(isA<PlatformException>()),
      );
      expect(await androidLocationEnabled(), isTrue);
    },
  );
}
