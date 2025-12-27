import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/attendance_model.dart';

class ExcelHelper {
  static Future<void> exportAttendanceToExcel(List<StudentRecord> students, String filename) async {
    try {
      var excel = Excel.createExcel();
      Sheet sheetObject = excel['Sheet1'];

      // Add Headers
      List<String> headers = ['S.No', 'Name', 'ID', 'Category', 'Attendance', 'Extra Data'];
      sheetObject.appendRow(headers.map((e) => TextCellValue(e)).toList());

      // Add Data
      for (int i = 0; i < students.length; i++) {
        var student = students[i];
        List<CellValue> row = [
          IntCellValue(i + 1),
          TextCellValue(student.studentName),
          TextCellValue(student.studentId),
          TextCellValue(student.category),
          TextCellValue(student.isPresent ? 'Present' : 'Absent'),
          TextCellValue(student.extraData),
        ];
        sheetObject.appendRow(row);
      }

      // Save to temporary file
      var fileBytes = excel.save();
      var directory = await getTemporaryDirectory();
      
      // Ensure filename ends with .xlsx
      if (!filename.endsWith('.xlsx')) {
        filename += '.xlsx';
      }
      
      File file = File('${directory.path}/$filename');
      await file.writeAsBytes(fileBytes!);

      // Share the file
      await Share.shareXFiles([XFile(file.path)], text: 'Attendance Export: $filename');
      
    } catch (e) {
      // debugPrint("Error exporting excel: $e");
      // Re-throw or handle error as needed
      throw Exception("Failed to export Excel: $e");
    }
  }
}
