import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xFFC2410C)),
    darkTheme: ThemeData(colorSchemeSeed: const Color(0xFFC2410C), brightness: Brightness.dark),
    home: Home(prefs),
  ));
}

class Home extends StatefulWidget {
  const Home(this.prefs, {super.key});
  final SharedPreferences prefs;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int page = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: IndexedStack(index: page, children: [StopwatchPage(widget.prefs), TodoPage(widget.prefs)]),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (i) => setState(() => page = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.timer), label: 'Stopwatch'),
            NavigationDestination(icon: Icon(Icons.checklist), label: 'To-do'),
          ],
        ),
      );
}

class StopwatchPage extends StatefulWidget {
  const StopwatchPage(this.prefs, {super.key});
  final SharedPreferences prefs;
  @override
  State<StopwatchPage> createState() => _StopwatchState();
}

class _StopwatchState extends State<StopwatchPage> {
  late int start = widget.prefs.getInt('start') ?? 0;
  late int total = widget.prefs.getInt('total') ?? 0;
  late List<int> laps = (widget.prefs.getStringList('laps') ?? []).map(int.parse).toList();
  Timer? timer;

  int get now => DateTime.now().millisecondsSinceEpoch;
  int get elapsed => total + (start > 0 ? now - start : 0);

  @override
  void initState() {
    super.initState();
    if (start > 0) run();
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  void run() => timer = Timer.periodic(const Duration(milliseconds: 30), (_) => setState(() {}));

  void save() {
    widget.prefs.setInt('start', start);
    widget.prefs.setInt('total', total);
    widget.prefs.setStringList('laps', [for (final l in laps) '$l']);
  }

  void toggle() {
    setState(() {
      if (start > 0) {
        total = elapsed;
        start = 0;
        timer?.cancel();
      } else {
        start = now;
        run();
      }
    });
    save();
  }

  void lapOrReset() {
    setState(() {
      if (start > 0) {
        laps.add(elapsed);
      } else {
        total = 0;
        laps.clear();
      }
    });
    save();
  }

  String fmt(int ms) {
    String two(int n) => '$n'.padLeft(2, '0');
    return '${two(ms ~/ 60000)}:${two(ms ~/ 1000 % 60)}.${two(ms ~/ 10 % 100)}';
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            SizedBox.square(
              dimension: 220,
              child: Stack(fit: StackFit.expand, children: [
                CircularProgressIndicator(
                  value: elapsed % 60000 / 60000,
                  strokeWidth: 10,
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                ),
                Center(
                  child: Text(fmt(elapsed),
                      style: const TextStyle(fontSize: 40, fontFeatures: [FontFeature.tabularFigures()])),
                ),
              ]),
            ),
            const SizedBox(height: 24),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              OutlinedButton(
                onPressed: elapsed > 0 ? lapOrReset : null,
                child: Text(start > 0 || total == 0 ? 'Lap' : 'Reset'),
              ),
              const SizedBox(width: 16),
              FilledButton(onPressed: toggle, child: Text(start > 0 ? 'Stop' : 'Start')),
            ]),
            const SizedBox(height: 16),
            for (var i = laps.length - 1; i >= 0; i--)
              Text('Lap ${i + 1}    ${fmt(laps[i] - (i > 0 ? laps[i - 1] : 0))}',
                  style: const TextStyle(fontSize: 18, height: 1.8)),
          ]),
        ),
      );
}

class TodoPage extends StatefulWidget {
  const TodoPage(this.prefs, {super.key});
  final SharedPreferences prefs;
  @override
  State<TodoPage> createState() => _TodoState();
}

class _TodoState extends State<TodoPage> {
  late List todos = jsonDecode(widget.prefs.getString('todos') ?? '[]');
  final input = TextEditingController();

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void change(VoidCallback action) {
    setState(action);
    widget.prefs.setString('todos', jsonEncode(todos));
  }

  void add() {
    final text = input.text.trim();
    if (text.isEmpty) return;
    change(() => todos.add({'text': text, 'done': false}));
    input.clear();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: input,
            onSubmitted: (_) => add(),
            decoration: InputDecoration(
              hintText: 'Add a task',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(icon: const Icon(Icons.add), tooltip: 'Add task', onPressed: add),
            ),
          ),
        ),
        Expanded(
          child: ListView(children: [
            for (final t in todos)
              CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                value: t['done'],
                onChanged: (v) => change(() => t['done'] = v),
                title: Text(t['text'],
                    style: TextStyle(decoration: t['done'] ? TextDecoration.lineThrough : null)),
                secondary: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete task',
                  onPressed: () => change(() => todos.remove(t)),
                ),
              ),
          ]),
        ),
      ]);
}
