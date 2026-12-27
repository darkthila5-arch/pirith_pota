import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const maroon = Color(0xFF4A0E1B), night = Color(0xFF120D0E), gold = Color(0xFFE8B84A);
late SharedPreferences prefs;
final dark = ValueNotifier(true);
final favs = ValueNotifier<Set<String>>({});

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  dark.value = prefs.getBool('dark') ?? true;
  favs.value = (prefs.getStringList('favs') ?? []).toSet();
  runApp(ValueListenableBuilder<bool>(
    valueListenable: dark,
    builder: (_, d, __) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'පිරිත් පොත',
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Sinhala',
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFB7791F), brightness: d ? Brightness.dark : Brightness.light),
        scaffoldBackgroundColor: d ? night : const Color(0xFFFFF7EA),
      ),
      home: const Home(),
    ),
  ));
}

void toggleFav(String id) {
  final s = {...favs.value};
  if (!s.remove(id)) s.add(id);
  favs.value = s;
  prefs.setStringList('favs', s.toList());
}

class Item {
  final String id, name, pali, cat, time, text, meaning;
  Item(Map<String, dynamic> j)
      : id = j['id'], name = j['name'], pali = j['pali'], cat = j['cat'], time = j['time'], text = j['text'], meaning = j['meaning'];
  bool get hasText => !text.startsWith('(');
  bool get hasAudio => const {'karaniya', 'mangala', 'ratana', 'bojjhanga'}.contains(id);
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Item> all = [];
  int tab = 0;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final s = await rootBundle.loadString('assets/data/pirith.json');
      final l = (jsonDecode(s) as List).map((e) => Item(e)).toList();
      if (mounted) setState(() => all = l);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  void open(Item it) => Navigator.push(context, PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => Reader(it),
        transitionsBuilder: (_, a, __, child) => FadeTransition(
          opacity: a,
          child: SlideTransition(position: Tween(begin: const Offset(0, .05), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(a), child: child),
        ),
      ));

  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('පිරිත් පොත', style: TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: const Icon(Icons.contrast), onPressed: () {
            dark.value = !dark.value;
            prefs.setBool('dark', dark.value);
          }),
        ],
      ),
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: favs,
        builder: (_, f, __) {
          final list = all.where((i) => tab == 0 || f.contains(i.id)).toList();
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: ListView(key: ValueKey(tab), padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
              if (error != null) Text('දෝෂයක්: $error'),
              if (tab == 0)
                Container(
                  margin: const EdgeInsets.only(bottom: 20),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), gradient: const LinearGradient(colors: [maroon, Color(0xFF7C2D32)])),
                  child: const Row(children: [
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('තෙරුවන් සරණයි', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: gold)),
                      Text('කියවන්න • සවන් දෙන්න', style: TextStyle(color: Colors.white70)),
                    ])),
                    Icon(Icons.spa_outlined, size: 56, color: gold),
                  ]),
                ),
              if (list.isEmpty && tab == 1) const Padding(padding: EdgeInsets.all(48), child: Text('ප්‍රියතම පිරිත් තවම නැත.', textAlign: TextAlign.center)),
              for (final it in list) ...[
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 6),
                  leading: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(14)),
                    child: Icon(it.hasAudio ? Icons.graphic_eq : Icons.menu_book_outlined, color: cs.onPrimaryContainer),
                  ),
                  title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${it.cat} • ${it.pali}'),
                  trailing: IconButton(icon: Icon(f.contains(it.id) ? Icons.bookmark : Icons.bookmark_border), onPressed: () => toggleFav(it.id)),
                  onTap: () => open(it),
                ),
                const Divider(height: 1),
              ],
            ]),
          );
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'මුල් පිටුව'),
          NavigationDestination(icon: Icon(Icons.bookmark_border), selectedIcon: Icon(Icons.bookmark), label: 'ප්‍රියතම'),
        ],
      ),
    );
  }
}

class Reader extends StatefulWidget {
  final Item it;
  const Reader(this.it, {super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  final player = AudioPlayer();
  Duration pos = Duration.zero, len = Duration.zero;
  PlayerState state = PlayerState.stopped;
  bool loop = false;
  double size = prefs.getDouble('size') ?? 21;

  @override
  void initState() {
    super.initState();
    player.onPositionChanged.listen((d) { if (mounted) setState(() => pos = d); });
    player.onDurationChanged.listen((d) { if (mounted) setState(() => len = d); });
    player.onPlayerStateChanged.listen((s) { if (mounted) setState(() => state = s); });
  }

  @override
  void dispose() {
    player.dispose();
    super.dispose();
  }

  Future<void> toggle() async {
    try {
      if (state == PlayerState.playing) {
        await player.pause();
      } else if (state == PlayerState.paused) {
        await player.resume();
      } else {
        await player.play(AssetSource('audio/${widget.it.id}.mp3'));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Play කළ නොහැක: $e')));
    }
  }

  void jump(int sec) {
    var t = pos.inSeconds + sec;
    if (t < 0) t = 0;
    if (t > len.inSeconds) t = len.inSeconds;
    player.seek(Duration(seconds: t));
  }

  String time(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext c) {
    final it = widget.it;
    final cs = Theme.of(c).colorScheme;
    final max = len.inMilliseconds.toDouble();
    return Scaffold(
      appBar: AppBar(title: Text(it.name), actions: [
        IconButton(icon: const Icon(Icons.text_increase), onPressed: () {
          setState(() => size = size >= 31 ? 17 : size + 2);
          prefs.setDouble('size', size);
        }),
      ]),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        Text(it.meaning, textAlign: TextAlign.center, style: TextStyle(color: cs.primary, height: 1.7)),
        const Divider(height: 36),
        Text(it.hasText ? it.text : 'මෙම සූත්‍රයේ පාඨය තවම එක් කර නැත.', textAlign: TextAlign.center, style: TextStyle(fontSize: size, height: 2)),
      ]),
      bottomNavigationBar: !it.hasAudio
          ? null
          : Material(
              color: cs.surfaceVariant,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Slider(
                      max: max > 0 ? max : 1,
                      value: max > 0 ? pos.inMilliseconds.toDouble().clamp(0.0, max) : 0,
                      onChanged: max > 0 ? (v) => player.seek(Duration(milliseconds: v.toInt())) : null,
                    ),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(time(pos)), Text(time(len))]),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                      IconButton(
                        icon: Icon(loop ? Icons.repeat_on : Icons.repeat),
                        onPressed: () {
                          setState(() => loop = !loop);
                          player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
                        },
                      ),
                      IconButton(icon: const Icon(Icons.replay_10), onPressed: () => jump(-10)),
                      IconButton.filled(iconSize: 36, icon: Icon(state == PlayerState.playing ? Icons.pause : Icons.play_arrow), onPressed: toggle),
                      IconButton(icon: const Icon(Icons.forward_10), onPressed: () => jump(10)),
                    ]),
                  ]),
                ),
              ),
            ),
    );
  }
}
