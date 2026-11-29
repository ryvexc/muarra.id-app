import 'package:muarra_app_v1/core/services/api_client.dart';
import 'package:muarra_app_v1/models/staff.dart';

class StaffService {
  Future<List<Staff>> getStaff() async {
    try {
      final response = await ApiClient.dio.get('/staff');

      final List<dynamic> data = response.data['data'];

      return data.map((item) => Staff.fromJson(item)).toList();
    } catch (e) {
      throw Exception('Gagal mengambil data staff: $e');
    }
  }
}
