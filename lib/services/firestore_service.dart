
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/attendance_model.dart';
import '../models/event_model.dart';
import 'central_db_repo.dart';
import 'dart:convert';

class FirestoreService implements CentralDbRepo {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String _collection = 'events';

  // Singleton
  static final FirestoreService _instance = FirestoreService._internal();
  factory FirestoreService() => _instance;
  FirestoreService._internal();

  @override
  Future<void> createEvent(EventModel event) async {
    // We use set() with assignment ID to ensure we can find it easily or overwrite if needed
    // Actually, create usually implies add(), but using event.id as docId is safer for idempotency
    await _db.collection(_collection).doc(event.id).set(event.toMap());
  }

  @override
  Future<List<EventModel>> getEventsForUser(String userId) async {
    // 1. Get all events (in a real app, we'd query by 'assignedTo' == userId)
    // But since the requirement is case-insensitive matching which Firestore doesn't support natively well,
    // and the dataset is small, we'll fetch query.
    
    // Firestore IS case sensitive. 
    // To support "User" vs "user", we should store a normalized field or just query directly.
    // Let's query directly for now.
    
    // OPTION A: Exact match
    // var snapshot = await _db.collection(_collection).where('assignedTo', isEqualTo: userId).get();
    
    // OPTION B: Fetch all and filter locally (Safer for small scale & case insensitive)
    var snapshot = await _db.collection(_collection).get();
    
    List<EventModel> events = snapshot.docs.map((doc) => EventModel.fromMap(doc.data(), doc.id)).toList();
    
    return events.where((e) => e.assignedTo.toLowerCase() == userId.toLowerCase()).toList();
  }

  @override
  Future<List<EventModel>> getAllEvents() async {
    var snapshot = await _db.collection(_collection).get();
    return snapshot.docs.map((doc) => EventModel.fromMap(doc.data(), doc.id)).toList();
  }

  @override
  Future<void> submitAttendance(String eventId, List<StudentRecord> records) async {
    // Update the document
    // We need to convert List<StudentRecord> to List<Map>
    List<Map<String, dynamic>> studentsMap = records.map((e) => e.toMap()).toList();
    
    await _db.collection(_collection).doc(eventId).update({
      'status': 'completed',
      'students': studentsMap,
      // 'timestamp': FieldValue.serverTimestamp(), // Optional: update timestamp
    });
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    await _db.collection(_collection).doc(eventId).delete();
  }
}
