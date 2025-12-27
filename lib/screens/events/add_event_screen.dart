
import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import '../../models/attendance_model.dart';
import '../../models/event_model.dart';
import '../../services/google_sheets_service.dart';

class AddEventScreen extends StatefulWidget {
  final String? initialEventName;
  const AddEventScreen({super.key, this.initialEventName});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _assignController = TextEditingController();
  
  String _statusMessage = "Select an Excel file to start.";
  List<StudentRecord> _allStudents = [];
  List<String> _headers = [];
  
  // Filter Logic
  String? _selectedFilterColumn;
  String? _selectedFilterValue;
  Set<String> _availableFilterValues = {};

  @override
  void initState() {
    super.initState();
    if (widget.initialEventName != null) {
      _nameController.text = widget.initialEventName!;
    }
  }

  bool _isProcessing = false;

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        _processExcel(result.files.single.path!);
      }
    } catch (e) {
      setState(() => _statusMessage = "Error: $e");
    }
  }

  void _processExcel(String path) {
    setState(() => _statusMessage = "Reading file...");
    
    var bytes = File(path).readAsBytesSync();
    var excel = Excel.decodeBytes(bytes);
    var table = excel.tables[excel.tables.keys.first];

    if (table == null) return;

    List<StudentRecord> temp = [];
    List<String> tempHeaders = [];

    // 1. Get Headers (Row 0)
    if (table.rows.isNotEmpty) {
      for(var cell in table.rows[0]) {
        tempHeaders.add(cell?.value?.toString() ?? '');
      }
    }

    // 2. Parse Rows (Row 1+)
    for (int i = 1; i < table.rows.length; i++) {
        var row = table.rows[i];
        if (row.length < 3) continue;

        String name = row[1]?.value?.toString() ?? '';
        String id = row[2]?.value?.toString() ?? '';
        
        // Dynamic Cols
        Map<String, String> extra = {};
        for(int c = 3; c < row.length; c++) {
           if (c < tempHeaders.length) {
              extra[tempHeaders[c]] = row[c]?.value?.toString() ?? '';
           }
        }
        
        temp.add(StudentRecord(
           studentName: name, 
           studentId: id, 
           category: '', 
           isPresent: false,
           extraData: jsonEncode(extra),
        ));
    }

    setState(() {
       _allStudents = temp;
       _headers = tempHeaders.sublist(3); // Only dynamic columns are filterable
       _statusMessage = "Loaded ${temp.length} students. Apply filters below.";
       _selectedFilterColumn = null;
       _selectedFilterValue = null;
    });
  }

  void _updateFilterValues(String? column) {
    if (column == null) return;
    
    Set<String> values = {};
    for (var s in _allStudents) {
       try {
         var data = jsonDecode(s.extraData);
         if (data[column] != null) {
           values.add(data[column].toString());
         }
       } catch (_) {}
    }
    
    setState(() {
      _selectedFilterColumn = column;
      _availableFilterValues = values;
      _selectedFilterValue = null;
    });
  }

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;
    if (_allStudents.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please upload student data.")));
      return;
    }

    // Filter Students
    List<StudentRecord> assignedStudents;
    if (_selectedFilterColumn != null && _selectedFilterValue != null) {
       assignedStudents = _allStudents.where((s) {
          try {
             var data = jsonDecode(s.extraData);
             return data[_selectedFilterColumn] == _selectedFilterValue;
          } catch (_) { return false; }
       }).toList();
    } else {
       // Or ask confirmation to assign ALL
       assignedStudents = _allStudents;
    }

    if (assignedStudents.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Filter resulted in 0 students.")));
        return;
    }

    setState(() => _isProcessing = true);

    EventModel newEvent = EventModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: _nameController.text,
      assignedTo: _assignController.text,
      status: 'pending',
      students: assignedStudents,
      timestamp: DateTime.now().toIso8601String(),
    );

    // Save to Google Sheets
    await GoogleSheetsService().createEvent(newEvent);

    if (mounted) {
       ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Event '${_nameController.text}' assigned to ${_assignController.text}!")));
       
       // Clear only assignment field to allow next assignment
       setState(() {
         _assignController.clear();
         _isProcessing = false;
       });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Create Event")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _nameController,
                readOnly: widget.initialEventName != null, // Lock if pre-filled
                decoration: const InputDecoration(labelText: "Event Name", border: OutlineInputBorder()),
                 validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _assignController,
                decoration: const InputDecoration(labelText: "Assign to User (Name/ID)", border: OutlineInputBorder(), hintText: "e.g. John"),
                validator: (v) => v!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 24),
              const Text("Student Data", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              if (_allStudents.isEmpty)
                ElevatedButton.icon(
                  onPressed: _pickFile, 
                  icon: const Icon(Icons.upload_file),
                  label: const Text("Upload Excel"),
                )
              else 
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Total Loaded: ${_allStudents.length}"),
                    const SizedBox(height: 8),
                    DropdownButton<String>(
                      hint: const Text("Filter by Column (Optional)"),
                      value: _selectedFilterColumn,
                      isExpanded: true,
                      items: _headers.map((h) => DropdownMenuItem(value: h, child: Text(h))).toList(),
                      onChanged: _updateFilterValues,
                    ),
                    if (_selectedFilterColumn != null) ...[
                      const SizedBox(height: 8),
                      DropdownButton<String>(
                        hint: const Text("Select Value"),
                        value: _selectedFilterValue,
                        isExpanded: true,
                        items: _availableFilterValues.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                        onChanged: (v) => setState(() => _selectedFilterValue = v),
                      ),
                    ],
                    const SizedBox(height: 8),
                    if (_selectedFilterValue != null)
                      Text("Selected Students: ${_allStudents.where((s) {
                        try {
                           var data = jsonDecode(s.extraData);
                           return data[_selectedFilterColumn] == _selectedFilterValue;
                        } catch (_) { return false; }
                      }).length}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                  ],
                ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : _createEvent,
                  child: _isProcessing ? const CircularProgressIndicator() : const Text("Assign & Identify Next"),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Finish / Go Back"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
