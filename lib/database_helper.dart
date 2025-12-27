
import 'dart:async';
import 'dart:io';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'models/attendance_model.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    Directory documentsDirectory = await getApplicationDocumentsDirectory();
    String path = join(documentsDirectory.path, "attendance_mobile.db");
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT,
        total_present INTEGER,
        total_absent INTEGER,
        filename TEXT,
        session_name TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER,
        student_name TEXT,
        student_id TEXT,
        is_present INTEGER,
        category TEXT,
        extra_data TEXT,
        FOREIGN KEY (session_id) REFERENCES sessions (id)
      )
    ''');
    
    // Indexes
    await db.execute("CREATE INDEX idx_session_id ON records (session_id)");
  }
  
  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle migrations if needed in future
  }

  // Operations

  Future<int> saveSession(AttendanceSession session, List<StudentRecord> records) async {
    final db = await database;
    // Transaction to ensure atomicity
    return await db.transaction((txn) async {
      int sessionId = await txn.insert('sessions', session.toMap());
      
      for (var record in records) {
        // Create new map with session_id
        var recordMap = record.toMap();
        recordMap['session_id'] = sessionId;
        await txn.insert('records', recordMap);
      }
      return sessionId;
    });
  }

  Future<List<AttendanceSession>> getAllSessions({String? dateFilter}) async {
    final db = await database;
    String query = "SELECT * FROM sessions";
    List<dynamic> args = [];
    
    if (dateFilter != null) {
      query += " WHERE timestamp LIKE ?";
      args.add("$dateFilter%");
    }
    
    query += " ORDER BY id DESC";
    
    final List<Map<String, dynamic>> maps = await db.rawQuery(query, args);
    return List.generate(maps.length, (i) {
      return AttendanceSession.fromMap(maps[i]);
    });
  }

  Future<List<StudentRecord>> getSessionRecords(int sessionId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'records',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    return List.generate(maps.length, (i) {
      return StudentRecord.fromMap(maps[i]);
    });
  }

  Future<void> updateSessionName(int sessionId, String newName) async {
    final db = await database;
    await db.update(
      'sessions',
      {'session_name': newName},
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> updateRecord(int recordId, bool isPresent) async {
    final db = await database;
    await db.update(
      'records',
      {'is_present': isPresent ? 1 : 0},
      where: 'id = ?',
      whereArgs: [recordId],
    );
    
    // Find session_id to recalculate
    List<Map> res = await db.query('records', columns: ['session_id'], where: 'id = ?', whereArgs: [recordId]);
    if (res.isNotEmpty) {
      int sessionId = res.first['session_id'];
      await _recalculateSessionTotals(db, sessionId);
    }
  }
  
  Future<void> _recalculateSessionTotals(DatabaseExecutor db, int sessionId) async {
    int totalPresent = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT count(*) FROM records WHERE session_id = ? AND is_present = 1", [sessionId])) ?? 0;
      
    int totalAbsent = Sqflite.firstIntValue(await db.rawQuery(
      "SELECT count(*) FROM records WHERE session_id = ? AND is_present = 0", [sessionId])) ?? 0;
      
    await db.update(
      'sessions',
      {'total_present': totalPresent, 'total_absent': totalAbsent},
      where: 'id = ?',
      whereArgs: [sessionId]
    );
  }

  Future<void> updateSessionBatch(int sessionId, List<Map<String, dynamic>> updates) async {
    // updates: list of maps like {'id': recordId, 'is_present': bool}
    final db = await database;
    await db.transaction((txn) async {
      for (var u in updates) {
        await txn.update(
          'records',
          {'is_present': (u['is_present'] == true) ? 1 : 0},
          where: 'id = ?',
          whereArgs: [u['id']],
        );
      }
      await _recalculateSessionTotals(txn, sessionId);
    });
  }
}
