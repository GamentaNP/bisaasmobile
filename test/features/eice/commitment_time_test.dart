import 'package:bisaasmobile/features/eice/presentation/eice_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('commitment target time', () {
    test('accepts a valid 24-hour time', () {
      expect(isValidTargetTime('00:00'), isTrue);
      expect(isValidTargetTime('07:05'), isTrue);
      expect(isValidTargetTime('21:30'), isTrue);
      expect(isValidTargetTime('23:59'), isTrue);
    });

    test('rejects out-of-range and malformed values', () {
      expect(isValidTargetTime('24:00'), isFalse);
      expect(isValidTargetTime('09:60'), isFalse);
      expect(isValidTargetTime('99:99'), isFalse);
      expect(isValidTargetTime('9:30'), isFalse);
      expect(isValidTargetTime('21:30:00'), isFalse);
      expect(isValidTargetTime('9:30 PM'), isFalse);
      expect(isValidTargetTime(''), isFalse);
    });
  });
}
