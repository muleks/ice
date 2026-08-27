import 'package:flutter_test/flutter_test.dart';
import 'package:farm_gate_app/models/farmer.dart';

void main() {
  group('Farmer registration flow', () {
    test('keeps email and address in the farmer record', () {
      final farmer = Farmer(
        name: 'Alice Farmer',
        phone: '+256700000001',
        nationalId: 'CM12345678',
        email: 'alice@example.com',
        address: 'Kampala, Uganda',
        gpsLatitude: 0.31,
        gpsLongitude: 32.58,
        passwordHash: 'hashed-pass',
      );

      final map = farmer.toMap();
      expect(map['email'], 'alice@example.com');
      expect(map['address'], 'Kampala, Uganda');

      final restored = Farmer.fromMap(map);
      expect(restored.email, 'alice@example.com');
      expect(restored.address, 'Kampala, Uganda');
    });
  });
}
