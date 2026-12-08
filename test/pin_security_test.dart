import 'package:flutter_test/flutter_test.dart';
import 'package:youtube_parental_control/data/security/pin_security_service.dart';
import 'package:youtube_parental_control/domain/models/parental_settings.dart';

void main() {
  test('PBKDF2 hashes and verifies matching PIN accurately', () {
    final salt = Pbkdf2Hasher.generateSalt();
    final hash = Pbkdf2Hasher.hashPin('4829', salt, iterations: 1000);

    expect(Pbkdf2Hasher.verifyPin('4829', salt, hash, iterations: 1000), isTrue);
    expect(Pbkdf2Hasher.verifyPin('4820', salt, hash, iterations: 1000), isFalse);
    expect(Pbkdf2Hasher.verifyPin('48291', salt, hash, iterations: 1000), isFalse);
  });

  test('validates PIN format (4-6 digits)', () {
    expect(PinSecurityService.isValidPinFormat('1234'), isTrue);
    expect(PinSecurityService.isValidPinFormat('123456'), isTrue);
    expect(PinSecurityService.isValidPinFormat('123'), isFalse);
    expect(PinSecurityService.isValidPinFormat('1234567'), isFalse);
    expect(PinSecurityService.isValidPinFormat('12ab'), isFalse);
  });

  test('serializes and deserializes per-day limits with range clamping', () {
    final serialized = ParentalSettings.serializePerDayLimits({
      1: 120,
      6: 999,
      7: 5,
    });
    final decoded = ParentalSettings.deserializePerDayLimits(serialized);
    expect(decoded[1], 120);
    expect(decoded[6], 720);
    expect(decoded[7], 15);
  });
}
