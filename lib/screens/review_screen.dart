import 'package:flutter/material.dart';
import '../services/google_sheets_service.dart';
import '../models/attendance_model.dart';
import '../database_helper.dart';
import '../utils/excel_helper.dart';
import 'attendance_screen.dart';

class ReviewScreen extends StatefulWidget {
  final List<StudentRecord> students;
  final String filename;
  final int? sessionId;
  final String? sessionName;

  const ReviewScreen({
    super.key,
    required this.students,
    required this.filename,
    this.sessionId,
    this.sessionName,
    this.isViewMode = false,
    this.eventId,
  });

  final bool isViewMode;
  final String? eventId;

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _isSaving = false;
  String _selectedTab = 'Present'; // 'Total', 'Present', 'Absent'

  int get presentCount => widget.students.where((s) => s.isPresent).length;
  int get absentCount => widget.students.length - presentCount;

  Future<void> _save() async {
    setState(() => _isSaving = true);
    
    try {
      if (widget.sessionId == null) {
        // Save New Session
        AttendanceSession session = AttendanceSession(
          timestamp: DateTime.now().toString().substring(0, 19), // YYYY-MM-DD HH:MM:SS
          totalPresent: presentCount,
          totalAbsent: absentCount,
          filename: widget.filename,
          sessionName: widget.sessionName ?? "Session ${DateTime.now().toString()}",
        );
        
        await DatabaseHelper().saveSession(session, widget.students);
        
        // Success handling moved to end to cover sync

      } else {
        // Update Existing Session
        // We need to construct batch updates
        List<Map<String, dynamic>> updates = [];
        for (var s in widget.students) {
           if (s.id != null) {
             updates.append({'id': s.id, 'is_present': s.isPresent});
           }
        }
        
        await DatabaseHelper().updateSessionBatch(widget.sessionId!, updates);
        
      }
      
      // 3. Sync to Central Service (if Event)
      if (widget.eventId != null) {
         await GoogleSheetsService().submitAttendance(widget.eventId!, widget.students);
      }
      
      if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Saved & Synced successfully!")));
          Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
         ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error saving: $e"), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _export() async {
    try {
      String filename = "Attendance_Export_${DateTime.now().millisecondsSinceEpoch}";
      if (widget.filename.isNotEmpty) {
        filename = "${widget.filename.split('.').first}_Export";
      }
      
      await ExcelHelper.exportAttendanceToExcel(widget.students, filename);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Export failed: $e"), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    List<StudentRecord> presentStudents = widget.students.where((s) => s.isPresent).toList();
    List<StudentRecord> absentStudents = widget.students.where((s) => !s.isPresent).toList();
    
    List<StudentRecord> displayList;
    if (_selectedTab == 'Total') {
      displayList = widget.students;
    } else if (_selectedTab == 'Absent') {
      displayList = absentStudents;
    } else {
      displayList = presentStudents;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Confirm Attendance"),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            tooltip: "Export to Excel",
            onPressed: _export,
          ),
          if (widget.isViewMode)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: "Edit Attendance",
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AttendanceScreen(
                      students: widget.students,
                      filename: widget.filename,
                      existingSessionId: widget.sessionId,
                      existingSessionName: widget.sessionName,
                    ),
                  ),
                );
              },
            ),
        ],
      ),
      body: Column(
        children: [
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatItem(
                    label: "Total", 
                    value: "${widget.students.length}", 
                    color: Colors.blue,
                    isSelected: _selectedTab == 'Total',
                    onTap: () => setState(() => _selectedTab = 'Total'),
                  ),
                  _StatItem(
                    label: "Present", 
                    value: "$presentCount", 
                    color: Colors.green,
                    isSelected: _selectedTab == 'Present',
                    onTap: () => setState(() => _selectedTab = 'Present'),
                  ),
                  _StatItem(
                    label: "Absent", 
                    value: "$absentCount", 
                    color: Colors.red,
                    isSelected: _selectedTab == 'Absent',
                    onTap: () => setState(() => _selectedTab = 'Absent'),
                  ),
                ],
              ),
            ),
          ),
           Padding(
            padding: const EdgeInsets.all(8.0),
            child: Text("$_selectedTab Students List:", style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: displayList.isEmpty
              ? Center(child: Text("No $_selectedTab students."))
              : ListView.builder(
                  itemCount: displayList.length,
                  itemBuilder: (context, index) {
                    var s = displayList[index];
                    return ListTile(
                      dense: true,
                      leading: CircleAvatar(
                        backgroundColor: s.isPresent ? Colors.green.withOpacity(0.2) : Colors.red.withOpacity(0.2),
                        child: Text("${index + 1}", style: const TextStyle(fontSize: 12)),
                      ),
                      title: Text(s.studentName),
                      subtitle: Text(s.studentId),
                      trailing: Icon(
                        s.isPresent ? Icons.check_circle : Icons.cancel,
                        color: s.isPresent ? Colors.green : Colors.red,
                        size: 20,
                      ),
                    );
                  },
                ),
          ),
          if (!widget.isViewMode)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving 
                    ? const CircularProgressIndicator() 
                    : const Text("Confirm & Finish", style: TextStyle(fontSize: 18)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  const _StatItem({
    required this.label, 
    required this.value, 
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: isSelected ? BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color, width: 2),
        ) : null,
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            Text(label, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

extension on List<Map<String, dynamic>> {
  void append(Map<String, dynamic> map) {
    add(map);
  }
}
