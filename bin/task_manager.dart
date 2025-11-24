import 'dart:io';
import 'dart:convert';
import 'package:task_manager/task.dart';
import 'package:task_manager/task_manager.dart';
import 'package:task_manager/storage.dart';
import 'package:task_manager/exceptions.dart';

Future<void> main(List<String> arguments) async {
  print('Welcome to Task Manager CLI!');
  await runApp();
}

Future<void> runApp() async {
  final manager = TaskManager();
  final storage = TaskStorage('tasks.json');
  
  // ลองโหลด Task ที่มีอยู่จากไฟล์
  List<Task> loadedTasks = await storage.loadTasks();
  loadedTasks.forEach((task) {
    manager.addTask(task); // เพิ่ม Task ที่โหลดจากไฟล์
  });

  // Show menu
  while (true) {
    print('\n--- Task Manager Menu ---');
    print('1. Add Task');
    print('2. Update Task');
    print('3. Remove Task');
    print('4. Search Task by Title');
    print('5. Save Tasks to File');
    print('6. Load Tasks from File');
    print('7. Exit');

    stdout.write('Choose an option: ');
    String? choice = stdin.readLineSync();

    switch (choice) {
      case '1':
        await addTask(manager);
        break;
      case '2':
        await updateTask(manager);
        break;
      case '3':
        await removeTask(manager);
        break;
      case '4':
        await searchTask(manager);
        break;
      case '5':
        await saveTasks(storage, manager);
        break;
      case '6':
        await loadTasks(storage, manager);
        break;
      case '7':
        print('Exiting...');
        return;
      default:
        print('Invalid choice. Please try again.');
    }
  }
}

Future<void> addTask(TaskManager manager) async {
  stdout.write('Enter task ID: ');
  String id = stdin.readLineSync()!;
  stdout.write('Enter task title: ');
  String title = stdin.readLineSync()!;
  stdout.write('Enter task description: ');
  String description = stdin.readLineSync()!;
  stdout.write('Enter due date (yyyy-mm-dd) or leave empty: ');
  String? dueDateStr = stdin.readLineSync();
  DateTime? dueDate;
  if (dueDateStr != null && dueDateStr.isNotEmpty) {
    try {
      dueDate = DateTime.parse(dueDateStr);
    } catch (e) {
      print('Invalid date format');
      return;
    }
  }
  
  final task = Task(id: id, title: title, description: description, dueDate: dueDate);
  if (manager.addTask(task)) {
    print('Task added: $task');
  } else {
    print('Task with ID $id already exists.');
  }
}

Future<void> updateTask(TaskManager manager) async {
  stdout.write('Enter task ID to update: ');
  String id = stdin.readLineSync()!;
  stdout.write('Enter new title (leave empty to keep current): ');
  String? title = stdin.readLineSync();
  stdout.write('Enter new description (leave empty to keep current): ');
  String? description = stdin.readLineSync();
  stdout.write('Enter new due date (yyyy-mm-dd) or leave empty: ');
  String? dueDateStr = stdin.readLineSync();
  DateTime? dueDate;
  if (dueDateStr != null && dueDateStr.isNotEmpty) {
    try {
      dueDate = DateTime.parse(dueDateStr);
    } catch (e) {
      print('Invalid date format');
      return;
    }
  }

  final updated = manager.updateTask(id, title: title, description: description, dueDate: dueDate);
  if (updated) {
    print('Task updated successfully!');
  } else {
    print('Task with ID $id not found.');
  }
}

Future<void> removeTask(TaskManager manager) async {
  stdout.write('Enter task ID to remove: ');
  String id = stdin.readLineSync()!;
  final removed = manager.removeTask(id);
  if (removed) {
    print('Task removed successfully!');
  } else {
    print('Task with ID $id not found.');
  }
}

Future<void> searchTask(TaskManager manager) async {
  stdout.write('Enter title to search for: ');
  String query = stdin.readLineSync()!;
  final results = manager.searchTasksByTitle(query);
  if (results.isEmpty) {
    print('No tasks found.');
  } else {
    print('Search results:');
    results.forEach((task) {
      print(task);
    });
  }
}

Future<void> saveTasks(TaskStorage storage, TaskManager manager) async {
  await storage.saveTasks(manager.allTasks);
  print('Tasks saved to file.');
}

Future<void> loadTasks(TaskStorage storage, TaskManager manager) async {
  List<Task> loadedTasks = await storage.loadTasks();
  loadedTasks.forEach((task) {
    manager.addTask(task); // Add tasks loaded from file
  });
  print('Tasks loaded from file.');
}

class TaskStorage {
  final String filePath;

  TaskStorage(this.filePath);

  Future<bool> saveTasks(List<Task> tasks) async {
    try {
      final file = File(filePath);
      final jsonList = tasks
          .map((task) => {
                'id': task.id,
                'title': task.title,
                'description': task.description,
                'dueDate': task.dueDate?.toIso8601String(),
                'isCompleted': task.isCompleted,
              })
          .toList();

      final jsonString = JsonEncoder.withIndent('  ').convert(jsonList);
      await file.writeAsString(jsonString);
      print('Saved ${tasks.length} tasks to $filePath');
      return true;
    } catch (e) {
      print('Error saving tasks: $e');
      return false;
    }
  }

  Future<List<Task>> loadTasks() async {
    try {
      final file = File(filePath);

      if (!await file.exists()) {
        print('No saved tasks found');
        return [];
      }

      final jsonString = await file.readAsString();
      final jsonList = jsonDecode(jsonString) as List;

      final tasks = jsonList.map((json) {
        return Task(
          id: json['id'] as String,
          title: json['title'] as String,
          description: json['description'] as String? ?? '',
          dueDate: json['dueDate'] != null
              ? DateTime.parse(json['dueDate'] as String)
              : null,
          isCompleted: json['isCompleted'] as bool? ?? false,
        );
      }).toList();

      print('Loaded ${tasks.length} tasks from $filePath');
      return tasks;
    } catch (e) {
      print('Error loading tasks: $e');
      return [];
    }
  }
}

class TaskManager {
  final List<Task> _tasks = [];
  final Map<String, Task> _taskMap = {};
  final Set<String> _taskIds = {};

  List<Task> get allTasks => List.unmodifiable(_tasks);

  bool addTask(Task task) {
    if (_taskIds.contains(task.id)) {
      return false; // Task ID must be unique
    }

    _tasks.add(task);
    _taskMap[task.id] = task;
    _taskIds.add(task.id);
    return true;
  }

  bool updateTask(String id, {String? title, String? description, DateTime? dueDate, bool? isCompleted}) {
    final task = _taskMap[id];
    if (task == null) return false;

    if (title != null && title.trim().isNotEmpty) task.title = title;
    if (description != null) task.description = description;
    if (dueDate != null) task.dueDate = dueDate;
    if (isCompleted != null) task.isCompleted = isCompleted;

    return true;
  }

  bool removeTask(String id) {
    final task = _taskMap[id];
    if (task == null) return false;

    _tasks.remove(task);
    _taskMap.remove(id);
    _taskIds.remove(id);
    return true;
  }

  List<Task> searchTasksByTitle(String query) {
    final q = query.toLowerCase();
    return _tasks.where((t) => t.title.toLowerCase().contains(q)).toList();
  }
}

class Task {
  final String id;
  String title;
  String description;
  DateTime? dueDate;
  bool isCompleted;

  Task({required this.id, required this.title, this.description = '', this.dueDate, this.isCompleted = false});

  @override
  String toString() {
    final status = isCompleted ? 'Completed' : 'Pending';
    final due = dueDate != null ? 'Due: ${dueDate!.toLocal().toString().split(' ')[0]}' : 'No due date';
    return 'Task: $title ($status) - $due';
  }
}
