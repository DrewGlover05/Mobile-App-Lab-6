import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'new_task_screen.dart';
import 'task.dart';
import 'task_db.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Task> _tasks = [];
  Task? _lastDeletedTask;
  bool _compactView = false;

  StreamSubscription<UserAccelerometerEvent>? _accelSub;
  StreamSubscription<GyroscopeEvent>? _gyroSub;

  DateTime _lastShakeTime = DateTime.now();
  DateTime _lastTwistTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    debugPrint('Home initState');
    _load();
    _initSensors();
  }

  void _initSensors() {
    // Sensor 1: Accelerometer (Shake device to undo last deleted task)
    _accelSub = userAccelerometerEventStream().listen(
      (event) {
        final g = math.sqrt(event.x * event.x + event.y * event.y + event.z * event.z);
        if (g > 15.0 && _lastDeletedTask != null) {
          final now = DateTime.now();
          if (now.difference(_lastShakeTime).inMilliseconds > 1000) {
            _lastShakeTime = now;
            _undoLastDelete();
          }
        }
      },
      onError: (Object e) => debugPrint('Accelerometer error: $e'),
    );

    // Sensor 2: Gyroscope (Twist device rotation to toggle Compact vs Detailed list view)
    _gyroSub = gyroscopeEventStream().listen(
      (event) {
        final rotSpeed = math.sqrt(event.y * event.y + event.z * event.z);
        if (rotSpeed > 3.0) {
          final now = DateTime.now();
          if (now.difference(_lastTwistTime).inMilliseconds > 1200) {
            _lastTwistTime = now;
            _toggleCompactView();
          }
        }
      },
      onError: (Object e) => debugPrint('Gyroscope error: $e'),
    );
  }

  @override
  void dispose() {
    _accelSub?.cancel();
    _gyroSub?.cancel();
    super.dispose();
  }

  Future<void> _undoLastDelete() async {
    final taskToRestore = _lastDeletedTask;
    if (taskToRestore == null) return;
    _lastDeletedTask = null;
    await TaskDb.insert(taskToRestore);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Shake detected: Restored "${taskToRestore.title}"!'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _toggleCompactView() {
    setState(() {
      _compactView = !_compactView;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Twist detected: Switched to ${_compactView ? 'Compact' : 'Detailed'} View!',
        ),
        duration: const Duration(seconds: 1),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _load() async {
    final tasks = await TaskDb.getAll();
    debugPrint('loaded ${tasks.length} tasks');
    if (!mounted) {
      return;
    }
    setState(() {
      _tasks = tasks;
    });
  }

  Future<void> _openNewTask() async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(builder: (context) => const NewTaskScreen()),
    );
    debugPrint('result: ${result?.title}');
    if (result != null) {
      final id = await TaskDb.insert(result);
      debugPrint('inserted id $id');
      await _load();
    }
  }

  Future<void> _openTask(Task task) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(builder: (context) => NewTaskScreen(task: task)),
    );
    debugPrint('edit result: ${result?.title}');
    if (result != null) {
      final count = await TaskDb.update(result);
      debugPrint('updated $count row(s)');
    }
    await _load();
  }

  Future<void> _confirmDelete(Task task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('${task.title} will be removed.'),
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
    debugPrint('confirmed: $confirmed');
    if (confirmed == true) {
      _lastDeletedTask = task;
      final count = await TaskDb.delete(task.id!);
      debugPrint('deleted $count row(s)');
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Deleted "${task.title}". Shake device to undo!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Task'),
        actions: [
          IconButton(
            icon: Icon(_compactView ? Icons.view_headline : Icons.view_agenda),
            tooltip: _compactView ? 'Switch to Detailed View' : 'Switch to Compact View',
            onPressed: _toggleCompactView,
          ),
        ],
      ),
      body: _tasks.isEmpty ? _buildEmpty() : _buildList(),
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewTask,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/pot.png', width: 140),
          const SizedBox(height: 16),
          const Text('No tasks yet', style: TextStyle(fontSize: 18)),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: _tasks.length,
      itemBuilder: (context, index) {
        final task = _tasks[index];
        return GestureDetector(
          onTap: () => _openTask(task),
          onLongPress: () => _confirmDelete(task),
          child: Card(
            color: task.color,
            child: Padding(
              padding: EdgeInsets.all(_compactView ? 10 : 16),
              child: _compactView ? _buildCompactContent(task) : _buildDetailedContent(task),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCompactContent(Task task) {
    return Row(
      children: [
        Expanded(
          child: Text(
            task.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (task.deadline != null)
          Text(
            formatDate(task.deadline!),
            style: const TextStyle(fontSize: 12),
          ),
        if (task.img != null) ...[
          const SizedBox(width: 8),
          const Icon(Icons.image, size: 18),
        ],
      ],
    );
  }

  Widget _buildDetailedContent(Task task) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                task.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                task.deadline == null
                    ? 'No date'
                    : 'Task on ${formatDate(task.deadline!)}',
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(task.description),
              ],
            ],
          ),
        ),
        if (task.img != null) ...[
          const SizedBox(width: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              task.img!,
              width: 64,
              height: 64,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          ),
        ],
      ],
    );
  }
}
