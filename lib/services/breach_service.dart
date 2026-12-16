import 'dart:convert';
import 'package:http/http.dart' as http;

class BreachService {
  final String _baseUrl = 'https://leakcheck.io/api/public';

  Future<List<String>> checkEmailBreaches(String email) async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl?check=$email'),
        headers: {'Accept': 'application/json'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        // 👇 Check if the API found anything
        if (data['found'] != null && data['found'] > 0) {
          List<String> breachList = [];

          // 👇 Parse the list of objects: [{"name": "Adobe", "date": "..."}]
          if (data['sources'] is List) {
            for (var source in data['sources']) {
              if (source['name'] != null) {
                breachList.add(source['name'].toString());
              }
            }
          }
          return breachList;
        }
      }
      return []; // Safe
    } catch (e) {
      print("LeakCheck Error: $e");
      throw Exception('Could not check email. Check your internet.');
    }
  }
}