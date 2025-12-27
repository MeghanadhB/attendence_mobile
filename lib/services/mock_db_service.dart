
import 'central_db_repo.dart';
import '../models/event_model.dart';
import '../models/attendance_model.dart';

class MockDbService implements CentralDbRepo {
  // Simulating Server Storage in Memory
  static final List<EventModel> _mockEvents = [];

  @override
  Future<void> createEvent(EventModel event) async {
    await Future.delayed(const Duration(seconds: 1)); // Simulate Network Latency
    _mockEvents.add(event);
  }

  @override
  Future<List<EventModel>> getEventsForUser(String userId) async {
    await Future.delayed(const Duration(seconds: 1));
    // Case-insensitive check for demo
    return _mockEvents.where((e) => e.assignedTo.toLowerCase() == userId.toLowerCase()).toList();
  }

  @override
  Future<List<EventModel>> getAllEvents() async {
    await Future.delayed(const Duration(seconds: 1));
    return _mockEvents;
  }

  @override
  Future<void> submitAttendance(String eventId, List<StudentRecord> records) async {
    await Future.delayed(const Duration(seconds: 1));
    
    int index = _mockEvents.indexWhere((e) => e.id == eventId);
    if (index != -1) {
       // Update with new status and records
       var old = _mockEvents[index];
       _mockEvents[index] = EventModel(
         id: old.id,
         name: old.name,
         assignedTo: old.assignedTo,
         status: 'completed',
         students: records,
         timestamp: old.timestamp,
       );
    }
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    _mockEvents.removeWhere((e) => e.id == eventId);
  }
}
