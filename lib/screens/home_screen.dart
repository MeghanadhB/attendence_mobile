
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import 'attendance_screen.dart';
import 'history_screen.dart';
import 'events/role_selection_screen.dart';
import '../models/attendance_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _statusMessage = "No file selected";
  bool _isLoading = false;

  Future<void> _pickFile() async {
    try {
      setState(() {
        _isLoading = true;
        _statusMessage = "Picking file...";
      });

      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        allowMultiple: false,
      );

      if (result != null) {
        String? filePath = result.files.single.path;
        if (filePath != null) {
          _processExcel(filePath);
        }
      } else {
        setState(() {
          _statusMessage = "No file selected";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _statusMessage = "Error: $e";
        _isLoading = false;
      });
    }
  }

  Future<void> _processExcel(String filePath) async {
    try {
      var bytes = File(filePath).readAsBytesSync();
      var excel = Excel.decodeBytes(bytes);
      
      // Assume first sheet
      var sheetName = excel.tables.keys.first;
      var table = excel.tables[sheetName];
      
      if (table == null || table.maxColumns < 3) {
        setState(() {
          _statusMessage = "Error: Excel must have at least 3 columns";
          _isLoading = false;
        });
        return;
      }

      // Convert to List of StudentRecord objects
      List<StudentRecord> students = [];
      
      // Assuming Row 0 is Header, start from 1
      // 0->S.No (Skip), 1->Name, 2->ID, 3+ -> Dynamic Categories
      
      // Get Headers from Row 0
      List<String> headers = [];
      if (table.rows.isNotEmpty) {
        var headerRow = table.rows[0];
        for (var i = 0; i < headerRow.length; i++) {
           headers.add(headerRow[i]?.value?.toString() ?? 'Column $i');
        }
      }

      // We start from 1 to skip header
      for (var i = 1; i < table.rows.length; i++) {
        var row = table.rows[i];
        if (row.length < 3) continue;
        
        // Helper to get string value
        String getVal(int idx) {
           if (idx >= row.length) return '';
           return row[idx]?.value?.toString() ?? '';
        }

        String name = getVal(1);
        String idData = getVal(2);
        
        if (name.isEmpty && idData.isEmpty) continue; // Skip empty rows

        // Old "Category" is now just the first dynamic column if exists, or empty
        String category = getVal(3);
        
        // Collect extra info for ALL dynamic columns (starting from index 3)
        Map<String, String> dynamicData = {};
        for(int c = 3; c < headers.length; c++) {
           // Key is Header Name, Value is Cell Value
           String key = headers[c];
           String val = getVal(c);
           if (val.isNotEmpty) {
             dynamicData[key] = val;
           }
        }
        
        String extraData = jsonEncode(dynamicData);

        students.add(StudentRecord(
          studentName: name,
          studentId: idData,
          category: category, // Keep for backward compat if needed, or use from extraData
          isPresent: false, 
          extraData: extraData,
        ));
      }

      if (students.isEmpty) {
        setState(() {
          _statusMessage = "No students found in file.";
          _isLoading = false;
        });
        return;
      }

      setState(() {
        _statusMessage = "Loaded ${students.length} students.";
        _isLoading = false;
      });

      // Navigate to Attendance Screen
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AttendanceScreen(
              students: students,
              filename: filePath.split(Platform.pathSeparator).last,
            ),
          ),
        );
      }

    } catch (e) {
       setState(() {
        _statusMessage = "Error reading Excel: $e";
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Attendance Management")),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_upload, size: 80, color: Colors.blue),
              const SizedBox(height: 16),
              const Text(
                "Welcome",
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                "Upload an Excel file to start taking attendance.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 32),
              if (_isLoading)
                 const CircularProgressIndicator()
              else ...[
                ElevatedButton.icon(
                  onPressed: _pickFile,
                  icon: const Icon(Icons.upload_file),
                  label: const Text("Upload Excel"),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                    textStyle: const TextStyle(fontSize: 18),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context, 
                      MaterialPageRoute(builder: (context) => const HistoryScreen())
                    );
                  },
                  icon: const Icon(Icons.history),
                  label: const Text("View History"),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () {
                    // Navigate to Role Selection (Admin/User)
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (context) => const RoleSelectionScreen()),
                    );
                  },
                  icon: const Icon(Icons.event),
                  label: const Text("Manage Events"),
                ),
              ],
              const SizedBox(height: 24),
              Text(
                _statusMessage,
                style: TextStyle(
                  color: _statusMessage.startsWith("Error") ? Colors.red : Colors.black,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
