import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'task.dart';

class TaskDb {
  static Database? _db;

  static Future<Database> _open() async {
    if (_db != null) {
      return _db!;
    }
    final folder = await getDatabasesPath();
    _db = await openDatabase(
      p.join(folder, 'tasks.db'),
      version: 3,
      onCreate: (db, version) async {
        debugPrint('onCreate: creating the tasks table');
        await db.execute('''
          CREATE TABLE tasks (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            description TEXT NOT NULL,
            deadline INTEGER,
            color INTEGER NOT NULL,
            img BLOB
          )
        ''');
      },
      onOpen: (db) async {
        try {
          final columns = await db.rawQuery('PRAGMA table_info(tasks)');
          final columnNames = columns.map((c) => c['name'] as String).toSet();
          if (columnNames.contains('image') && !columnNames.contains('img')) {
            debugPrint('onOpen: renaming image column to img');
            await db.execute('ALTER TABLE tasks RENAME COLUMN image TO img');
          } else if (!columnNames.contains('img')) {
            debugPrint('onOpen: adding img column');
            await db.execute('ALTER TABLE tasks ADD COLUMN img BLOB');
          }
        } catch (e) {
          debugPrint('onOpen schema check error: $e');
        }
      },
    );
    return _db!;
  }

  static Future<List<Task>> getAll() async {
    final db = await _open();
    final rows = await db.query('tasks', orderBy: 'id');
    return rows.map(Task.fromMap).toList();
  }


  static Future<int> insert(Task task) async {
    final db = await _open();
    return db.insert('tasks', task.toMap());
  }

  static Future<int> update(Task task) async {
    final db = await _open();
    return db.update(
      'tasks',
      task.toMap(),
      where: 'id = ?',
      whereArgs: [task.id],
    );
  }

  static Future<int> delete(int id) async {
    final db = await _open();
    return db.delete(
      'tasks',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}
