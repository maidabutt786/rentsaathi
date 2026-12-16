import 'package:flutter_test/flutter_test.dart';
import 'package:rentsaathi/core/validators.dart';

void main() {
  group('full name', () {
    test('accepts a normal Pakistani name', () {
      expect(validateFullName('Ayesha Khan'), isNull);
      expect(validateFullName("Muhammad Ali O'Neil"), isNull);
    });

    test('rejects short, long and symbol-heavy names', () {
      expect(validateFullName('A'), isNotNull);
      expect(validateFullName('A' * 51), isNotNull);
      expect(validateFullName('Ayesha 123'), isNotNull);
      expect(validateFullName('   '), isNotNull);
    });
  });

  group('email', () {
    test('accepts a normal email', () {
      expect(validateEmail('Student@Example.com'), isNull);
    });

    test('rejects bad formats', () {
      expect(validateEmail('not-an-email'), isNotNull);
      expect(validateEmail('a@b'), isNotNull);
      expect(validateEmail('a b@example.com'), isNotNull);
    });
  });

  group('password', () {
    test('accepts a strong password', () {
      expect(validatePassword('Rent@2026'), isNull);
      expect(passwordStrength('Rent@2026'), greaterThanOrEqualTo(3));
    });

    test('rejects weak passwords', () {
      expect(validatePassword('short'), isNotNull);
      expect(validatePassword('alllowercase1!'), isNotNull);
      expect(validatePassword('NoNumber!'), isNotNull);
      expect(validatePassword('NoSpecial1'), isNotNull);
    });

    test('confirmation must match', () {
      expect(validateConfirmPassword('Rent@2026', 'Rent@2026'), isNull);
      expect(validateConfirmPassword('Rent@2027', 'Rent@2026'), isNotNull);
    });
  });

  group('phone', () {
    test('accepts local and international Pakistani numbers', () {
      expect(validatePhone('03001234567'), isNull);
      expect(validatePhone('+923001234567'), isNull);
      expect(normalizePhone('03001234567'), '+923001234567');
    });

    test('rejects wrong lengths and prefixes', () {
      expect(validatePhone('0300123456'), isNotNull);
      expect(validatePhone('04001234567'), isNotNull);
    });
  });

  group('listing fields', () {
    test('validates title, description, price, area and images', () {
      expect(validateListingTitle('Bright room near UOG'), isNull);
      expect(validateListingTitle('Too short'), isNotNull);
      expect(validateDescription('A clean room with Wi-Fi, water and a study desk near campus.'), isNull);
      expect(validateDescription('Too short'), isNotNull);
      expect(validatePrice('15000'), isNull);
      expect(validatePrice('0'), isNotNull);
      expect(validatePrice('2000000'), isNotNull);
      expect(validateArea('250'), isNull);
      expect(validateArea('10'), isNotNull);
      expect(validateImages(2), isNotNull);
      expect(validateImages(3), isNull);
      expect(validateImages(11), isNotNull);
    });
  });
}
