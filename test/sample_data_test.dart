import 'package:flutter_test/flutter_test.dart';
import 'package:farm_gate_app/utils/sample_data.dart';

void main() {
  group('SampleData', () {
    test('returns sample products for the products screen', () {
      final products = SampleData.getSampleProducts();

      expect(products, isNotEmpty);
      expect(products.any((product) => product.cropName == 'Maize'), isTrue);
      expect(products.any((product) => product.cropName == 'Beans'), isTrue);
    });
  });
}
