
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/event_model.dart';
import '../models/attendance_model.dart';
import 'central_db_repo.dart';

class GoogleSheetsService implements CentralDbRepo {
  // Provided by User
  static const String _webAppUrl = "https://script.google.com/macros/s/AKfycbxMKljXQJ3DcBaFYaUcpnHG36oi4WiyrldtMbQMCzMz6smJmrCJisyZym8VXtjhj8U/exec";

  // Singleton
  static final GoogleSheetsService _instance = GoogleSheetsService._internal();
  factory GoogleSheetsService() => _instance;
  GoogleSheetsService._internal();

  /// Helper to handle 302 Redirects specifically for Apps Script
  Future<String> _postWithRedirects(Map<String, dynamic> jsonBody) async {
    try {
      final client = http.Client();
      final request = http.Request('POST', Uri.parse(_webAppUrl))
        ..followRedirects = false // crucial: we want to catch the 302 ourselves
        ..headers['content-type'] = 'application/json'
        ..body = jsonEncode(jsonBody);

      final streamedResponse = await client.send(request);
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 302 || response.statusCode == 303) {
        final location = response.headers['location'];
        if (location != null) {
          // Apps Script redirects to a GET for the text output
          final getResponse = await http.get(Uri.parse(location));
          return getResponse.body;
        }
      }
      
      // If it didn't redirect (unlikely for Apps Script but possible)
      // or if it was 200 OK immediately
      return response.body; 
    } catch (e) {
      throw Exception("Network Error: $e");
    }
  }

  @override
  Future<void> createEvent(EventModel event) async {
    String responseBody = await _postWithRedirects({
       "action": "create",
       "event": event.toMap()
    });
    
    print("GSHEETS CREATE RESPONSE: $responseBody");
    
    // Check for success or HTML error page content
    if (responseBody.contains("Moved Temporarily") || responseBody.contains("<HTML>")) {
       // This generally shouldn't happen with our manual redirect logic unless redirect failed
       throw Exception("Redirect Validation Failed. Check Server Logs.");
    }
    
    if (responseBody != "Success") {
       throw Exception("Server returned: $responseBody");
    }
  }

  @override
  Future<List<EventModel>> getEventsForUser(String userId) async {
    // GET requests usually follow redirects fine by default in standard http
    var all = await getAllEvents();
    return all.where((e) => e.assignedTo.toLowerCase() == userId.toLowerCase()).toList();
  }

  @override
  Future<List<EventModel>> getAllEvents() async {
    try {
      // For GET, we let http follow redirects (default true)
      var response = await http.get(Uri.parse(_webAppUrl));
      
      if (response.statusCode == 200) {
        // Safe check if response is HTML error
        if (response.body.trim().startsWith("<")) return [];

        List<dynamic> jsonList = jsonDecode(response.body);
        return jsonList.map((json) {
           return EventModel.fromMap(json, json['id']);
        }).toList();
      }
      return [];
    } catch (e) {
      print("GSHEETS ERROR: $e");
      return [];
    }
  }

  @override
  Future<void> submitAttendance(String eventId, List<StudentRecord> records) async {
    String responseBody = await _postWithRedirects({
       "action": "update",
       "eventId": eventId,
       "students": records.map((e) => e.toMap()).toList()
    });

    print("GSHEETS SUBMIT RESPONSE: $responseBody");

    if (responseBody != "Updated") {
       throw Exception("Server returned: $responseBody");
    }
  }

  @override
  Future<void> deleteEvent(String eventId) async {
      await _postWithRedirects({
        "action": "delete",
        "eventId": eventId
      });
  }
}
