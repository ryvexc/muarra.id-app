import 'package:dio/dio.dart';
import 'package:muarra_app_v1/core/services/api_client.dart';

class AbsenService {
  Future<Map<String, dynamic>> submitAbsen({
    required String staffId,
    required String photoPath,
  }) async {
    try {
      final formData = FormData.fromMap({
        'staff_id': staffId,
        'photo': await MultipartFile.fromFile(photoPath),
      });

      final response = await ApiClient.dio.post(
        '/staff/post-absen',
        data: formData,
      );

      return Map<String, dynamic>.from(response.data);
    } on DioException catch (e) {
      final data = e.response?.data;

      final message = data is Map ? data['message']?.toString() : null;

      throw Exception(message ?? 'Gagal mengirim absensi.');
    } catch (e) {
      throw Exception('Gagal mengirim absensi: $e');
    }
  }
}
