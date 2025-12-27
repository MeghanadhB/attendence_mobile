
import 'package:flutter/material.dart';
import '../../services/google_sheets_service.dart';
import '../../models/event_model.dart';
import '../attendance_screen.dart';



class UserEventListScreen extends StatefulWidget {
  final String userId;
  const UserEventListScreen({super.key, required this.userId});

  @override
  State<UserEventListScreen> createState() => _UserEventListScreenState();
}

class _UserEventListScreenState extends State<UserEventListScreen> {
  // final FirestoreService _dbService = FirestoreService(); // Removed field
  List<EventModel> _events = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  Future<void> _loadEvents() async {
    setState(() => _isLoading = true);
    // In real app, we would authenticate and get userId
    // Here we use the entered ID
    var list = await GoogleSheetsService().getEventsForUser(widget.userId);
    if (mounted) {
      setState(() {
        _events = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _openEvent(EventModel event) async {
    // Navigate to Attendance Screen with pre-filled students
    // We need to allow passing just the List<StudentRecord> to AttendanceScreen
    // Reusing existing screen
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AttendanceScreen(
          students: event.students,
          filename: event.name, 
          eventId: event.id,
        ),
      ),
    );
    
    // Auto-refresh when returning from attendance/review
    _loadEvents(); 
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Events for ${widget.userId}")),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : _events.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.event_busy, size: 64, color: Colors.grey),
                    const SizedBox(height: 16),
                    Text("No events assigned to '${widget.userId}'"),
                    TextButton(onPressed: _loadEvents, child: const Text("Refresh")),
                  ],
                ),
              )
            : ListView.builder(
                itemCount: _events.length,
                itemBuilder: (context, index) {
                  var e = _events[index];
                  return Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: e.status == 'completed' ? Colors.green : Colors.orange,
                        child: Icon(e.status == 'completed' ? Icons.check : Icons.timer),
                      ),
                      title: Text(e.name),
                      subtitle: Text("Status: ${e.status}\nStudents: ${e.students.length}"),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => _openEvent(e),
                    ),
                  );
                },
              ),
    );
  }
}
