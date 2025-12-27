
import '../models/event_model.dart';
import '../models/attendance_model.dart';

abstract class CentralDbRepo {
  Future<void> createEvent(EventModel event);
  Future<List<EventModel>> getEventsForUser(String userId);
  Future<List<EventModel>> getAllEvents(); // For Admin
  Future<void> submitAttendance(String eventId, List<StudentRecord> data);
  Future<void> deleteEvent(String eventId);
}
