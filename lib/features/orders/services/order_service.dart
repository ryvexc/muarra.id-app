import 'package:muarra_app_v1/core/services/api_client.dart';

class OrderService {
  Future<Map<String, dynamic>> createOrder({
    required String custName,
    required String cashierId,
    required String paymentType,
    String? discountCode,
    required List<Map<String, dynamic>> orderItems,
  }) async {
    try {
      final response = await ApiClient.dio.post(
        '/orders',
        data: {
          'cust_name': custName,
          'cashier_id': cashierId,
          'payment_type': paymentType,
          if (discountCode != null && discountCode.isNotEmpty)
            'discount_code': discountCode,
          'orderItems': orderItems,
        },
      );

      return Map<String, dynamic>.from(response.data);
    } catch (e) {
      throw Exception('Gagal membuat order: $e');
    }
  }

  Future<List<Map<String, dynamic>>> getOrders() async {
    final response = await ApiClient.dio.get('/orders');

    final data = response.data['data'] as List;

    return data.map((e) => Map<String, dynamic>.from(e)).toList();
  }
}
