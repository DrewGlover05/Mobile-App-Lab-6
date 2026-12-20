import 'package:material_ui/material_ui.dart';
import 'dart:typed_data';

class Task {
  final int? id;
  final String title;
  final String description;
  final DateTime? deadline;
  final Color color;
  final Uint8List? img;

  const Task({
    this.id,
    required this.title,
    required this.description,
    required this.deadline,
    required this.color,
    this.img,
  });

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'description': description,
      'deadline': deadline?.millisecondsSinceEpoch,
      'color': color.toARGB32(),
      'img': img,
    };
  }

  factory Task.fromMap(Map<String, Object?> map) {
    final deadline = map['deadline'] as int?;
    return Task(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: map['description'] as String,
      deadline: deadline == null ? null : DateTime.fromMillisecondsSinceEpoch(deadline),
      color: Color(map['color'] as int),
      img: (map['img'] ?? map['image']) as Uint8List?,
    );
  }
}

String formatDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}
