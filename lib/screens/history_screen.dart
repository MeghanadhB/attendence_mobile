
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../database_helper.dart';
import '../models/attendance_model.dart';
import '../utils/excel_helper.dart';
import 'attendance_screen.dart';
import 'review_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<AttendanceSession> _sessions = [];
  bool _isLoading = true;
  String? _dateFilter; // YYYY-MM-DD

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() => _isLoading = true);
    var list = await DatabaseHelper().getAllSessions(dateFilter: _dateFilter);
    if (mounted) {
      setState(() {
        _sessions = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _openSession(AttendanceSession session) async {
    // Load records
    var records = await DatabaseHelper().getSessionRecords(session.id!);
    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReviewScreen(
            students: records,
            filename: session.filename,
            sessionId: session.id,
            sessionName: session.sessionName,
            isViewMode: true, // New parameter to indicate history view
          ),
        ),
      ).then((_) => _loadSessions()); // Refresh on return
    }
  }

  Future<void> _renameSession(AttendanceSession session) async {
    TextEditingController controller = TextEditingController(text: session.sessionName);
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Rename Session"),
        content: TextField(controller: controller, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          TextButton(
            onPressed: () async {
              if (controller.text.isNotEmpty) {
                 await DatabaseHelper().updateSessionName(session.id!, controller.text);
                 Navigator.pop(context);
                 _loadSessions();
              }
            },
            child: const Text("Save"),
          )
        ],
      ),
    );
  }
  
  Future<void> _pickDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2023),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        _dateFilter = DateFormat('yyyy-MM-dd').format(picked);
      });
      _loadSessions();
    }
  }
  
  void _clearFilter() {
    setState(() {
      _dateFilter = null;
    });
    _loadSessions();
  }

  Future<void> _exportSession(AttendanceSession session) async {
    try {
      var records = await DatabaseHelper().getSessionRecords(session.id!);
      
      String filename = "Attendance_${session.sessionName}_${session.timestamp}";
      // Sanitize filename
      filename = filename.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
      
      await ExcelHelper.exportAttendanceToExcel(records, filename);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Export failed: $e"), backgroundColor: Colors.red));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("History"),
        actions: [
           IconButton(
             icon: const Icon(Icons.calendar_month),
             onPressed: _pickDate,
             tooltip: "Filter Date",
           ),
           if (_dateFilter != null)
             IconButton(
               icon: const Icon(Icons.clear, color: Colors.red),
               onPressed: _clearFilter,
             )
        ],
      ),
      body: _isLoading
        ? const Center(child: CircularProgressIndicator())
        : _sessions.isEmpty
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.history_toggle_off, size: 60, color: Colors.grey),
                    const SizedBox(height: 10),
                    Text(
                      _dateFilter != null 
                        ? "No sessions found for $_dateFilter" 
                        : "No history found.",
                      style: const TextStyle(color: Colors.grey, fontSize: 16),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                itemCount: _sessions.length,
                itemBuilder: (context, index) {
                  final session = _sessions[index];
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: ListTile(
                      title: Text(session.sessionName, style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("File: ${session.filename}"),
                          Text(
                            "Date: ${session.timestamp} | Present: ${session.totalPresent} | Absent: ${session.totalAbsent}",
                            style: const TextStyle(fontSize: 12),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.share, color: Colors.blue),
                            onPressed: () => _exportSession(session),
                            tooltip: "Export",
                          ),
                          IconButton(
                            icon: const Icon(Icons.edit, color: Colors.grey),
                            onPressed: () => _renameSession(session),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () => _openSession(session),
                    ),
                  );
                },
              ),
    );
  }
}
