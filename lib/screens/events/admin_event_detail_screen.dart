
import 'package:flutter/material.dart';
import '../../models/event_model.dart';
import '../../models/attendance_model.dart';
import '../../services/google_sheets_service.dart';
import '../../services/central_db_repo.dart';
import 'add_event_screen.dart';
import '../review_screen.dart';

class AdminEventDetailScreen extends StatefulWidget {
  final String eventName;
  final List<EventModel> assignments;

  const AdminEventDetailScreen({
    super.key, 
    required this.eventName, 
    required this.assignments
  });

  @override
  State<AdminEventDetailScreen> createState() => _AdminEventDetailScreenState();
}

class _AdminEventDetailScreenState extends State<AdminEventDetailScreen> {
  late List<EventModel> _currentAssignments;

  @override
  void initState() {
    super.initState();
    _currentAssignments = widget.assignments;
  }

  Future<void> _refresh() async {
    // Reload data for this event name
    var all = await GoogleSheetsService().getAllEvents();
    setState(() {
      _currentAssignments = all.where((e) => e.name == widget.eventName).toList();
    });
  }

  Future<void> _deleteAssignment(String id) async {
    bool? confirm = await showDialog(
      context: context, 
      builder: (c) => AlertDialog(
        title: const Text("Delete Assignment?"),
        content: const Text("This will remove this user's assignment. This cannot be undone."),
        actions: [
          TextButton(onPressed: ()=>Navigator.pop(c, false), child: const Text("Cancel")),
          TextButton(onPressed: ()=>Navigator.pop(c, true), child: const Text("Delete", style: TextStyle(color: Colors.red))),
        ],
      )
    );

    if (confirm == true) {
       await GoogleSheetsService().deleteEvent(id);
       _refresh();
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Assignment removed.")));
    }
  }

  // Calculate Overview Stats
  Map<String, int> get _stats {
    int totalStudents = 0;
    int totalPresent = 0;
    int totalAbsent = 0;
    int pendingUsers = 0;

    for (var e in _currentAssignments) {
        totalStudents += e.students.length;
        if (e.status == 'completed') {
           int p = e.students.where((s) => s.isPresent).length;
           totalPresent += p;
           totalAbsent += (e.students.length - p);
        } else {
           pendingUsers++;
        }
    }
    return {
      'total': totalStudents,
      'present': totalPresent,
      'absent': totalAbsent,
      'pendingUsers': pendingUsers
    };
  }

  @override
  Widget build(BuildContext context) {
    var stats = _stats;
    
    return Scaffold(
      appBar: AppBar(title: Text(widget.eventName)),
      body: Column(
        children: [
          // Overview Section
          Card(
            margin: const EdgeInsets.all(16),
            color: Colors.blue.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                   const Text("Event Overview", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                   const SizedBox(height: 16),
                   Row(
                     mainAxisAlignment: MainAxisAlignment.spaceAround,
                     children: [
                        _DetailStat("Total Students", "${stats['total']}", Colors.blue),
                        _DetailStat("Present", "${stats['present']}", Colors.green),
                        _DetailStat("Absent", "${stats['absent']}", Colors.red),
                     ],
                   ),
                   const SizedBox(height: 10),
                   Text("${stats['pendingUsers']} users still pending", style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(8.0),
            child: Text("Assignments", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _currentAssignments.length,
              itemBuilder: (context, index) {
                var e = _currentAssignments[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: e.status == 'completed' ? Colors.green : Colors.orange,
                    child: Icon(e.status == 'completed' ? Icons.check : Icons.timer, color: Colors.white),
                  ),
                  title: Text("Assigned to: ${e.assignedTo}"),
                  subtitle: Text("${e.students.length} Students"),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(e.status.toUpperCase(), style: TextStyle(
                        color: e.status == 'completed' ? Colors.green : Colors.orange,
                        fontWeight: FontWeight.bold
                      )),
                      PopupMenuButton<String>(
                        onSelected: (value) async {
                           if (value == 'edit') {
                              // Navigate to Review Screen (which allows edit/export)
                              await Navigator.push(
                                context, 
                                MaterialPageRoute(
                                  builder: (_) => ReviewScreen(
                                    students: e.students, 
                                    filename: e.name,
                                    eventId: e.id,
                                    isViewMode: true, // Enables Edit button
                                    sessionName: "${e.name} - ${e.assignedTo}",
                                  )
                                )
                              );
                              // Refresh on return
                              _refresh();
                           } else if (value == 'delete') {
                              _deleteAssignment(e.id);
                           }
                        },
                        itemBuilder: (context) => [
                          const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit, color: Colors.blue), SizedBox(width: 8), Text("View / Edit")])),
                          const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete, color: Colors.red), SizedBox(width: 8), Text("Delete Assignment")])),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.person_add),
        label: const Text("Add User"),
        onPressed: () async {
          // Navigate to AddEventScreen with pre-filled Name
          await Navigator.push(
            context,
            MaterialPageRoute(
               builder: (_) => AddEventScreen(initialEventName: widget.eventName)
            )
          );
          // In a real app we'd reload the list here. 
          // For now, since MockDb is static, we can pop back to refresh the main list
          // Or we can implement a reload.
          if (mounted) {
             Navigator.pop(context); // Pop to trigger refresh in main screen
          }
        },
      ),
    );
  }
}

class _DetailStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _DetailStat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
