import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

const maroon = Color(0xFF4A0E1B), night = Color(0xFF16070C), gold = Color(0xFFE8B84A);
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
        colorScheme: ColorScheme.fromSeed(seedColor: gold, brightness: d ? Brightness.dark : Brightness.light),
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
  bool get ready => !text.startsWith('(');
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Item> all = [];
  String cat = 'සියල්ල';
  String? error;
  bool onlyFav = false;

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

  @override
  Widget build(BuildContext c) {
    final cats = ['සියල්ල', ...{for (final i in all) i.cat}];
    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder<Set<String>>(
          valueListenable: favs,
          builder: (_, f, __) {
            final list = all.where((i) => (cat == 'සියල්ල' || i.cat == cat) && (!onlyFav || f.contains(i.id))).toList();
            return ListView(padding: const EdgeInsets.all(16), children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(colors: [maroon, Color(0xFF9A3B2C)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                ),
                child: Row(children: [
                  const Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('පිරිත් පොත', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: gold)),
                      Text('සෙත් වේවා!', style: TextStyle(color: Colors.white70)),
                    ]),
                  ),
                  IconButton(color: gold, icon: Icon(onlyFav ? Icons.favorite : Icons.favorite_border), onPressed: () => setState(() => onlyFav = !onlyFav)),
                  IconButton(color: gold, icon: const Icon(Icons.brightness_6), onPressed: () {
                    dark.value = !dark.value;
                    prefs.setBool('dark', dark.value);
                  }),
                ]),
              ),
              const SizedBox(height: 14),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final k in cats)
                    Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(k), selected: k == cat, onSelected: (_) => setState(() => cat = k))),
                ]),
              ),
              const SizedBox(height: 8),
              if (error != null) Text('පිරිත් load කිරීමේ දෝෂයක්: $error'),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                child: Column(key: ValueKey('$cat$onlyFav${all.length}'), children: [
                  for (var n = 0; n < list.length; n++) card(c, list[n], n, f),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget card(BuildContext c, Item it, int n, Set<String> f) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + n * 90),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 30 * (1 - t)), child: child)),
        child: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: Theme.of(c).colorScheme.surfaceVariant.withOpacity(.55),
            borderRadius: BorderRadius.circular(22),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              leading: const CircleAvatar(radius: 24, backgroundColor: maroon, child: Icon(Icons.spa, color: gold)),
              title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(it.ready ? '${it.pali} • ${it.time}' : 'පාඨය තවම එක් කර නැත'),
              trailing: IconButton(icon: Icon(f.contains(it.id) ? Icons.favorite : Icons.favorite_border), onPressed: () => toggleFav(it.id)),
              onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => Reader(it))),
            ),
          ),
        ),
      );
}

class Reader extends StatefulWidget {
  final Item it;
  const Reader(this.it, {super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  final tts = FlutterTts();
  final player = AudioPlayer();
  late final parts = widget.it.text.split('\n\n');
  late final keys = List.generate(parts.length, (_) => GlobalKey());
  double size = prefs.getDouble('size') ?? 21;
  bool playing = false, mp3 = false, started = false;
  int at = 0, run = 0;

  @override
  void initState() {
    super.initState();
    player.onPlayerComplete.listen((_) {
      if (mounted) setState(() { playing = false; started = false; });
    });
    rootBundle.load('assets/audio/${widget.it.id}.mp3').then((_) => mp3 = true).catchError((_) => false);
  }

  @override
  void dispose() {
    run++;
    tts.stop();
    player.dispose();
    super.dispose();
  }

  void say(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> toggle() async {
    final mine = ++run;
    if (playing) {
      setState(() => playing = false);
      mp3 ? await player.pause() : await tts.stop();
      return;
    }
    setState(() => playing = true);
    try {
      if (mp3) {
        started ? await player.resume() : await player.play(AssetSource('audio/${widget.it.id}.mp3'));
        started = true;
        return;
      }
      if (await tts.isLanguageAvailable('si-LK') != true) {
        say('සිංහල voice එක නැත. Google Text-to-speech එකෙන් Sinhala voice data install කරන්න.');
        if (mounted) setState(() => playing = false);
        return;
      }
      await tts.setLanguage('si-LK');
      await tts.setSpeechRate(.4);
      await tts.awaitSpeakCompletion(true);
      while (mounted && mine == run && at < parts.length) {
        setState(() {});
        final k = keys[at].currentContext;
        if (k != null) Scrollable.ensureVisible(k, duration: const Duration(milliseconds: 500), alignment: .3);
        await tts.speak(parts[at].replaceAll(RegExp(r'\(.*?\)|-'), ''));
        if (mine == run) at++;
      }
      if (mounted && mine == run) setState(() { playing = false; at = 0; });
    } catch (e) {
      if (mounted) {
        say('Play කිරීමට නොහැකි විය: $e');
        setState(() => playing = false);
      }
    }
  }

  @override
  Widget build(BuildContext c) {
    final it = widget.it;
    return Scaffold(
      appBar: AppBar(title: Text(it.name), backgroundColor: Colors.transparent),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var i = 0; i < parts.length; i++)
            AnimatedContainer(
              key: keys[i],
              duration: const Duration(milliseconds: 400),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: playing && !mp3 && i == at ? gold.withOpacity(.2) : Colors.transparent, borderRadius: BorderRadius.circular(18)),
              child: Text(parts[i], textAlign: TextAlign.center, style: TextStyle(fontSize: size, height: 1.9)),
            ),
          const SizedBox(height: 16),
          Text(it.meaning, textAlign: TextAlign.center, style: const TextStyle(color: gold, height: 1.7)),
          Slider(min: 16, max: 34, value: size, onChanged: (v) {
            setState(() => size = v);
            prefs.setDouble('size', v);
          }),
        ]),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: it.ready
          ? FloatingActionButton.extended(
              onPressed: toggle,
              backgroundColor: gold,
              foregroundColor: maroon,
              icon: Icon(playing ? Icons.pause : Icons.play_arrow),
              label: Text(playing ? 'නවත්වන්න' : 'අසන්න'),
            )
          : null,
    );
  }
}
