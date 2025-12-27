import 'package:flutter/material.dart';
import '../../services/google_sheets_service.dart';
import '../../models/event_model.dart';
import 'add_event_screen.dart';
import 'admin_event_detail_screen.dart';

class AdminEventScreen extends StatefulWidget {
  const AdminEventScreen({super.key});

  @override
  State<AdminEventScreen> createState() => _AdminEventScreenState();
}

class _AdminEventScreenState extends State<AdminEventScreen> {
  final GoogleSheetsService _dbService = GoogleSheetsService();
  Map<String, List<EventModel>> _groupedEvents = {};

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    var list = await _dbService.getAllEvents();
    // Group by Name
    Map<String, List<EventModel>> temp = {};
    for (var e in list) {
       if (!temp.containsKey(e.name)) {
         temp[e.name] = [];
       }
       temp[e.name]!.add(e);
    }
    setState(() => _groupedEvents = temp);
  }

  @override
  Widget build(BuildContext context) {
    var eventNames = _groupedEvents.keys.toList();
    
    return Scaffold(
      appBar: AppBar(title: const Text("Admin Dashboard")),
      body: eventNames.isEmpty 
          ? const Center(child: Text("No events found. Tap + to add.")) 
          : ListView.builder(
              itemCount: eventNames.length,
              itemBuilder: (context, index) {
                String name = eventNames[index];
                List<EventModel> group = _groupedEvents[name]!;
                
                int totalStudents = group.fold(0, (sum, e) => sum + e.students.length);
                int completedAssignments = group.where((e) => e.status == 'completed').length;
                
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  child: ListTile(
                    title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    subtitle: Text("${group.length} Assignments | $totalStudents Students Total"),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text("$completedAssignments/${group.length} Done", style: TextStyle(
                          color: completedAssignments == group.length ? Colors.green : Colors.orange,
                          fontWeight: FontWeight.bold
                        )),
                        const Icon(Icons.arrow_forward_ios, size: 14),
                      ],
                    ),
                    onTap: () async {
                      await Navigator.push(
                        context, 
                        MaterialPageRoute(
                          builder: (_) => AdminEventDetailScreen(eventName: name, assignments: group)
                        )
                      );
                      _refresh(); // Refresh on return to update stats
                    },
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        child: const Icon(Icons.add),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEventScreen()));
          _refresh();
        },
      ),
    );
  }
}
