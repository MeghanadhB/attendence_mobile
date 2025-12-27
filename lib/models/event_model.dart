
import 'dart:convert';
import 'attendance_model.dart';

class EventModel {
  String id;
  String name;
  String assignedTo; // User ID or Name
  String status; // 'pending', 'completed'
  List<StudentRecord> students;
  String timestamp;

  EventModel({
    required this.id,
    required this.name,
    required this.assignedTo,
    required this.status,
    required this.students,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'assignedTo': assignedTo,
      'status': status,
      'students': jsonEncode(students.map((e) => e.toMap()).toList()),
      'timestamp': timestamp,
    };
  }

  factory EventModel.fromMap(Map<String, dynamic> map, String docId) {
    var rawStudents = map['students'];
    List<StudentRecord> studentList = [];
    
    if (rawStudents is String) {
        // Cached or offline format often stores as JSON string
        var decoded = jsonDecode(rawStudents) as List;
        studentList = decoded.map((e) => StudentRecord.fromMap(e)).toList();
    } else if (rawStudents is List) {
        // Firestore might store as valid array if we chose that, but sticking to JSON string for consistent Excel mapping structure
        // Actually, let's support List too
        studentList = (rawStudents as List).map((e) => StudentRecord.fromMap(e)).toList();
    }

    return EventModel(
      id: docId,
      name: map['name'] ?? '',
      assignedTo: map['assignedTo'] ?? '',
      status: map['status'] ?? 'pending',
      students: studentList,
      timestamp: map['timestamp'] ?? '',
    );
  }
}
