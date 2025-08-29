import 'package:http/http.dart' as http;
import 'dart:convert';

Future<void> saveFcmToken(String employeeId, String token) async {
  final response = await http.post(
    Uri.parse('http://10.176.21.109:4000/api/save-token'),
    headers: {'Content-Type': 'application/json'},
    body: jsonEncode({
      'employee_id': employeeId,
      'token': token,
    }),
  );

  if (response.statusCode == 200) {
    print("✅ FCM token saved to server");
  } else {
    print("❌ Failed to save FCM token: ${response.body}");
  }
}
