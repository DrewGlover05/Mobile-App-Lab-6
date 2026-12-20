import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'task.dart';
import 'task_db.dart';

class NewTaskScreen extends StatefulWidget {
  final Task? task;

  const NewTaskScreen({super.key, this.task});

  @override
  State<NewTaskScreen> createState() => _NewTaskScreenState();
}

class _NewTaskScreenState extends State<NewTaskScreen> {
  static const List<Color> _colors = [
    Color(0xFFFFE082),
    Color(0xFFC5E1A5),
    Color(0xFF81D4FA),
    Color(0xFFF8BBD0),
  ];

  static const double _highAltitudeHpa = 900;

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _picker = ImagePicker();
  DateTime? _deadline;
  Color _color = _colors.first;
  Uint8List? _image;
  String? _titleError;
  StreamSubscription<BarometerEvent>? _barometer;
  double? _pressure;

  @override
  void initState() {
    super.initState();
    debugPrint('NewTask initState');
    final task = widget.task;
    if (task != null) {
      _titleController.text = task.title;
      _descriptionController.text = task.description;
      _deadline = task.deadline;
      _color = task.color;
      _image = task.img;
    }
    _barometer = barometerEventStream().listen(
          (event) {
        final pressure = event.pressure.roundToDouble();
        if (pressure == _pressure) {
          return;
        }
        setState(() {
          _pressure = pressure;
        });
      },
      onError: (Object error) {
        debugPrint('barometer error: $error');
      },
    );
    debugPrint('barometer listen');
  }

  @override
  void dispose() {
    debugPrint('NewTask dispose');
    _barometer?.cancel();
    debugPrint('barometer cancel');
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _highAltitude {
    final pressure = _pressure;
    return pressure != null && pressure < _highAltitudeHpa;
  }

  double _boilingPoint(double hPa) {
    return 1 / (1 / 373.15 - 8.314 * math.log(hPa / 1013.25) / 40660) - 273.15;
  }

  Widget _buildAltitudeTip() {
    final pressure = _pressure!;
    final boil = _boilingPoint(pressure).round();
    return Card(
      color: Theme.of(context).colorScheme.tertiaryContainer,
      child: ListTile(
        leading: const Icon(Icons.landscape),
        title: const Text('High altitude'),
        subtitle: Text(
          'Air pressure is ${pressure.round()} hPa, so water boils at about '
              '$boil °C. Cook a little longer than the task says.',
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
    );
    debugPrint('picked: $picked');
    if (picked != null) {
      setState(() {
        _deadline = picked;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 800,
      imageQuality: 80,
    );
    debugPrint('image: ${file?.name}');
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    debugPrint('image size: ${bytes.length} bytes');
    if (!mounted) {
      return;
    }
    setState(() {
      _image = bytes;
    });
  }

  void _done() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = 'Title is required';
      });
      return;
    }
    final task = Task(
      id: widget.task?.id,
      title: title,
      description: _descriptionController.text.trim(),
      deadline: _deadline,
      color: _color,
      img: _image,
    );
    Navigator.pop(context, task);
  }

  Future<void> _deleteTask() async {
    final task = widget.task;
    if (task == null || task.id == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Task'),
        content: Text('Are you sure you want to delete "${task.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TaskDb.delete(task.id!);
      if (!mounted) {
        return;
      }
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.task == null ? 'New Task' : 'Edit Task'),
        actions: [
          if (widget.task != null)
            IconButton(
              icon: const Icon(Icons.delete),
              tooltip: 'Delete Task',
              onPressed: _deleteTask,
            ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            if (_highAltitude) ...[
              _buildAltitudeTip(),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'Title',
                border: const OutlineInputBorder(),
                errorText: _titleError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descriptionController,
              minLines: 3,
              maxLines: null,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month),
              title: Text(_deadline == null ? 'Pick a date' : formatDate(_deadline!)),
              onTap: _pickDate,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final c in _colors)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _color = c;
                      });
                    },
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c == _color ? Colors.black : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (_image != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  _image!,
                  height: 200,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Gallery'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickImage(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Camera'),
                  ),
                ),
              ],
            ),
            if (_image != null)
              TextButton(
                onPressed: () {
                  setState(() {
                    _image = null;
                  });
                },
                child: const Text('Remove image'),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _done,
              child: const Text('Done'),
            ),
            if (widget.task != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _deleteTask,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Delete Task', style: TextStyle(color: Colors.red)),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
