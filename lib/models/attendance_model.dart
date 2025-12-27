
class AttendanceSession {
  final int? id;
  final String timestamp;
  final int totalPresent;
  final int totalAbsent;
  final String filename;
  final String sessionName;

  AttendanceSession({
    this.id,
    required this.timestamp,
    required this.totalPresent,
    required this.totalAbsent,
    required this.filename,
    required this.sessionName,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'timestamp': timestamp,
      'total_present': totalPresent,
      'total_absent': totalAbsent,
      'filename': filename,
      'session_name': sessionName,
    };
  }

  factory AttendanceSession.fromMap(Map<String, dynamic> map) {
    return AttendanceSession(
      id: map['id'],
      timestamp: map['timestamp'],
      totalPresent: map['total_present'] ?? 0,
      totalAbsent: map['total_absent'] ?? 0,
      filename: map['filename'] ?? '',
      sessionName: map['session_name'] ?? '',
    );
  }
}

class StudentRecord {
  final int? id;
  final int? sessionId;
  final String studentName;
  final String studentId;
  final bool isPresent;
  final String category;
  final String extraData;

  StudentRecord({
    this.id,
    this.sessionId,
    required this.studentName,
    required this.studentId,
    required this.isPresent,
    required this.category,
    required this.extraData,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'session_id': sessionId,
      'student_name': studentName,
      'student_id': studentId,
      'is_present': isPresent ? 1 : 0,
      'category': category,
      'extra_data': extraData,
    };
  }

  factory StudentRecord.fromMap(Map<String, dynamic> map) {
    return StudentRecord(
      id: map['id'],
      sessionId: map['session_id'],
      studentName: map['student_name'] ?? '',
      studentId: map['student_id'] ?? '',
      isPresent: (map['is_present'] == 1),
      category: map['category'] ?? '',
      extraData: map['extra_data'] ?? '{}',
    );
  }
}
