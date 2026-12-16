import 'package:flutter_test/flutter_test.dart';
import 'package:rentsaathi/models/listing.dart';

void main() {
  test('parses the website ai map and per-image results', () {
    final listing = Listing.fromMap('abc', {
      'ownerId': 'owner-1',
      'title': 'Bright room near UOG',
      'price': 15000,
      'areaSqft': 220,
      'roomType': 'single',
      'genderRule': 'any',
      'city': 'Gujrat',
      'address': 'Near campus',
      'location': {'lat': 32.57, 'lng': 74.07},
      'images': ['a.jpg', 'b.jpg', 'c.jpg'],
      'status': 'active',
      'ai': {
        'status': 'done',
        'fraudScore': 6.6,
        'fraudLabel': 'verified',
        'mode': 'bootstrap',
        'reasons': ['All photos look original.'],
        'images': [
          {'url': 'a.jpg', 'label': 'original', 'genuineProb': 0.93},
          {'url': 'b.jpg', 'label': 'fake_or_reused', 'stockOrReusedProb': 0.88, 'duplicateOf': 'listing-2', 'similarity': 0.91},
        ],
      },
    });

    expect(listing.title, 'Bright room near UOG');
    expect(listing.lat, 32.57);
    expect(listing.ai?.isDone, isTrue);
    expect(listing.ai?.fraudLabel, 'verified');
    expect(listing.ai?.images.length, 2);
    expect(listing.ai?.images.first.isOriginal, isTrue);
    expect(listing.ai?.images[1].duplicateOf, 'listing-2');
  });

  test('a listing without ai is still readable and marked pending by the UI', () {
    final listing = Listing.fromMap('abc', {
      'ownerId': 'owner-1',
      'title': 'Room',
      'price': 1000,
      'images': ['a.jpg', 'b.jpg', 'c.jpg'],
      'location': {'lat': 1, 'lng': 2},
    });
    expect(listing.ai, isNull);
    expect(listing.isActive, isTrue);
  });
}
