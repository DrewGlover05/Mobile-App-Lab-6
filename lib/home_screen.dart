import 'package:material_ui/material_ui.dart';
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

  @override
  void initState() {
    super.initState();
    debugPrint('Home initState');
    _load();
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
      final count = await TaskDb.delete(task.id!);
      debugPrint('deleted $count row(s)');
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Task')),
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
              padding: const EdgeInsets.all(16),
              child: Row(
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
              ),
            ),
          ),
        );
      },
    );
  }
}
