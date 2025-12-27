import 'dart:convert';
import 'package:flutter/material.dart';
import '../models/attendance_model.dart';
import 'review_screen.dart';

class AttendanceScreen extends StatefulWidget {
  final List<StudentRecord> students;
  final String filename;
  
  // If editing an existing session
  final int? existingSessionId;
  final String? existingSessionName;

  const AttendanceScreen({
    super.key, 
    required this.students, 
    required this.filename,
    this.existingSessionId,
    this.existingSessionName,
    this.eventId,
  });

  final String? eventId; // ID of the remote event (if any)

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late List<StudentRecord> _filteredStudents;
  String _searchQuery = "";
  
  late Map<String, bool> _attendanceState; // studentId -> isPresent
  
  // Dynamic Filtering
  // Category Name -> List of all possible values
  final Map<String, List<String>> _allFilters = {};
  
  // Category Name -> List of selected values
  final Map<String, List<String>> _selectedFilters = {};

  @override
  void initState() {
    super.initState();
    _filteredStudents = widget.students;
    _attendanceState = {
      for (var s in widget.students) s.studentId: s.isPresent
    };
    
    _initializeFilters();
  }

  void _initializeFilters() {
    // 1. Process dynamic 'extraData'
    // Structure: extraData is JSON string: {"ColumnName": "Value", ...}
    Map<String, Set<String>> tempFilters = {};

    for (var s in widget.students) {
      // Standard Category
      if (s.category.isNotEmpty) {
        if (!tempFilters.containsKey("Category")) {
          tempFilters["Category"] = {};
        }
        tempFilters["Category"]!.add(s.category);
      }

      // Dynamic Columns
      if (s.extraData.isNotEmpty && s.extraData != '{}') {
        try {
          Map<String, dynamic> data = jsonDecode(s.extraData);
          data.forEach((key, value) {
            String valStr = value.toString().trim();
            if (valStr.isNotEmpty) {
               if (!tempFilters.containsKey(key)) {
                 tempFilters[key] = {};
               }
               tempFilters[key]!.add(valStr);
            }
          });
        } catch (e) {
          // ignore parsing error
        }
      }
    }

    // Convert Sets to Sorted Lists
    _allFilters.clear();
    tempFilters.forEach((key, valueMode) {
      if (valueMode.isNotEmpty) { // Only add if options exist
        var list = valueMode.toList()..sort();
        _allFilters[key] = list;
      }
    });
  }

  void _applyFilters() {
    setState(() {
      _filteredStudents = widget.students.where((s) {
        // 1. Text Search
        bool matchesSearch = _searchQuery.isEmpty ||
            s.studentName.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            s.studentId.toLowerCase().contains(_searchQuery.toLowerCase()) ||
            s.category.toLowerCase().contains(_searchQuery.toLowerCase());
            
        // 2. Dynamic Categories Filter
        // Logic: For each active filter category, the student must match ONE of the selected values (OR logic within category).
        // AND logic across different categories.
        bool matchesFilters = true;
        
        if (_selectedFilters.isNotEmpty) {
           _selectedFilters.forEach((filterKey, selectedValues) {
             if (selectedValues.isEmpty) return;
             
             String studentValue = "";
             
             if (filterKey == "Category") {
               studentValue = s.category;
             } else {
               // Check extraData
               try {
                  if (s.extraData.isNotEmpty) {
                    var data = jsonDecode(s.extraData);
                    studentValue = data[filterKey]?.toString() ?? "";
                  }
               } catch (_) {}
             }
             
             if (!selectedValues.contains(studentValue)) {
               matchesFilters = false;
             }
           });
        }
            
        return matchesSearch && matchesFilters;
      }).toList();
    });
  }

  void _filter(String query) {
    _searchQuery = query;
    _applyFilters();
  }

  void _toggle(String studentId) {
    setState(() {
      _attendanceState[studentId] = !(_attendanceState[studentId] ?? false);
    });
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) {
        // Local state for the dialog options
        // We clone the current selections so we can Cancel/Apply
        Map<String, List<String>> tempSelected = {};
        _selectedFilters.forEach((k, v) => tempSelected[k] = List.from(v));
        
        String? selectedCategory = _allFilters.isNotEmpty ? _allFilters.keys.first : null;

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("Filters"),
              content: SizedBox(
                width: double.maxFinite,
                height: 400, // Fixed height for split view
                child: _allFilters.isEmpty
                    ? const Center(child: Text("No filterable columns found."))
                    : Row(
                        children: [
                          // Left Side: Categories
                          Expanded(
                            flex: 2,
                            child: Container(
                              decoration: BoxDecoration(
                                border: Border(right: BorderSide(color: Colors.grey.shade300)),
                              ),
                              child: ListView(
                                children: _allFilters.keys.map((catKey) {
                                  int count = tempSelected[catKey]?.length ?? 0;
                                  bool isSelected = selectedCategory == catKey;
                                  
                                  return ListTile(
                                    title: Text(
                                      catKey, 
                                      style: TextStyle(
                                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                        fontSize: 14,
                                      )
                                    ),
                                    trailing: count > 0 
                                      ? Container(
                                          padding: const EdgeInsets.all(6),
                                          decoration: const BoxDecoration(
                                            color: Colors.blue, 
                                            shape: BoxShape.circle
                                          ),
                                          child: Text(
                                            "$count", 
                                            style: const TextStyle(color: Colors.white, fontSize: 10)
                                          ),
                                        ) 
                                      : null,
                                    selected: isSelected,
                                    onTap: () {
                                      setStateDialog(() {
                                        selectedCategory = catKey;
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                          
                          // Right Side: Options
                          Expanded(
                            flex: 3,
                            child: selectedCategory == null 
                                ? const SizedBox()
                                : ListView(
                                    children: _allFilters[selectedCategory]!.map((option) {
                                      bool isChecked = tempSelected[selectedCategory]?.contains(option) ?? false;
                                      
                                      return CheckboxListTile(
                                        title: Text(option),
                                        value: isChecked,
                                        controlAffinity: ListTileControlAffinity.leading,
                                        onChanged: (bool? value) {
                                          setStateDialog(() {
                                            if (tempSelected[selectedCategory!] == null) {
                                              tempSelected[selectedCategory!] = [];
                                            }
                                            
                                            if (value == true) {
                                              tempSelected[selectedCategory!]!.add(option);
                                            } else {
                                              tempSelected[selectedCategory!]!.remove(option);
                                              // Clean up empty list
                                              if (tempSelected[selectedCategory!]!.isEmpty) {
                                                 tempSelected.remove(selectedCategory!);
                                              }
                                            }
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                          ),
                        ],
                      ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    // Clear all
                    setStateDialog(() {
                      tempSelected.clear();
                    });
                  },
                  child: const Text("Clear All"),
                ),
                TextButton(
                  onPressed: () {
                    // Apply filters in main screen
                    setState(() {
                      _selectedFilters.clear();
                      _selectedFilters.addAll(tempSelected);
                    });
                    _applyFilters();
                    Navigator.pop(context);
                  },
                  child: const Text("Apply"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _goToReview() {
    // Compile current state into a list
    List<StudentRecord> finalState = widget.students.map((s) {
      return StudentRecord(
        id: s.id,
        sessionId: s.sessionId,
        studentName: s.studentName,
        studentId: s.studentId,
        isPresent: _attendanceState[s.studentId] ?? false,
        category: s.category,
        extraData: s.extraData,
      );
    }).toList();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewScreen(
          students: finalState,
          filename: widget.filename,
          sessionId: widget.existingSessionId,
          sessionName: widget.existingSessionName,
          eventId: widget.eventId, // Pass event ID
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    int presentCount = _attendanceState.values.where((v) => v).length;
    int total = widget.students.length;
    
    // Count active filters
    int activeFiltersCount = 0;
    _selectedFilters.forEach((k, v) => activeFiltersCount += v.length);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingSessionId != null ? "Edit Attendance" : "Mark Attendance"),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: Text("$presentCount / $total", style: const TextStyle(fontWeight: FontWeight.bold))),
          ),
          Stack(
            children: [
              IconButton(
                icon: Icon(
                  Icons.filter_list, 
                  color: activeFiltersCount > 0 ? Colors.amber : null
                ),
                onPressed: _showFilterDialog,
              ),
              if (activeFiltersCount > 0)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                    constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                    child: Text(
                      "$activeFiltersCount",
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: const InputDecoration(
                labelText: "Search (Name, ID, Category)",
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: _filter,
            ),
          ),
          if (activeFiltersCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              color: Colors.amber.withOpacity(0.2),
              width: double.infinity,
              child: Text(
                "Active Filters: ${_selectedFilters.entries.where((e) => e.value.isNotEmpty).map((e) => "${e.key} (${e.value.length})").join(', ')}",
                style: const TextStyle(fontStyle: FontStyle.italic, fontSize: 12),
              ),
            ),
          Expanded(
            child: ListView.builder(
              itemCount: _filteredStudents.length,
              itemBuilder: (context, index) {
                final student = _filteredStudents[index];
                bool isPresent = _attendanceState[student.studentId] ?? false;

                return CheckboxListTile(
                  title: Text(student.studentName),
                  subtitle: Text("${student.studentId} • ${student.category}"),
                  value: isPresent,
                  onChanged: (val) => _toggle(student.studentId),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _goToReview,
        icon: const Icon(Icons.check),
        label: const Text("Review & Save"),
      ),
    );
  }
}
