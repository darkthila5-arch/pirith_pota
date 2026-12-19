import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const maroon = Color(0xFF4A0E1B), gold = Color(0xFFE8B84A), cream = Color(0xFFFFF6E5), saffron = Color(0xFFD9822B);
final themeMode = ValueNotifier<ThemeMode>(ThemeMode.light);
final favs = ValueNotifier<Set<String>>({});
late SharedPreferences prefs;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  prefs = await SharedPreferences.getInstance();
  favs.value = (prefs.getStringList('favs') ?? []).toSet();
  themeMode.value = prefs.getBool('dark') == true ? ThemeMode.dark : ThemeMode.light;
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  runApp(const PirithApp());
}

ThemeData _theme(Brightness b) {
  final dark = b == Brightness.dark;
  return ThemeData(
    fontFamily: 'Sinhala',
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: saffron, brightness: b, primary: dark ? gold : maroon),
    scaffoldBackgroundColor: dark ? const Color(0xFF17090C) : cream,
  );
}

class PirithApp extends StatelessWidget {
  const PirithApp({super.key});
  @override
  Widget build(BuildContext c) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (_, m, __) => MaterialApp(
          title: 'පිරිත් පොත',
          debugShowCheckedModeBanner: false,
          themeMode: m,
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          home: const Splash(),
        ),
      );
}

/// Lotus drawn with paths. t = bloom progress 0..1
class LotusPainter extends CustomPainter {
  final double t;
  LotusPainter(this.t);
  void petal(Canvas c, double len, double w, double ang, Color col) {
    c.save();
    c.rotate(ang);
    final p = Path()
      ..quadraticBezierTo(w, -len * .5, 0, -len)
      ..quadraticBezierTo(-w, -len * .5, 0, 0);
    c.drawPath(p, Paint()..color = col);
    c.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.5..color = maroon.withOpacity(.35));
    c.restore();
  }
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    c.translate(r, s.height * .72);
    c.drawCircle(Offset(0, -r * .5), r * .9 * t, Paint()..shader = RadialGradient(colors: [gold.withOpacity(.35), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(0, -r * .5), radius: r)));
    final spread = t * 1.0;
    final layers = [
      [r * .95, r * .42, .95, const Color(0xFFC77D1E)],
      [r * .85, r * .38, .62, const Color(0xFFE0A33A)],
      [r * .78, r * .34, .3, const Color(0xFFF0C25C)],
    ];
    for (final l in layers) {
      final a = (l[2] as double) * spread;
      for (final sgn in [-1.0, 1.0]) { petal(c, (l[0] as double) * t, l[1] as double, sgn * a, l[3] as Color); }
    }
    petal(c, r * .9 * t, r * .36, 0, const Color(0xFFFFE08A));
    final wave = Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = gold.withOpacity(.6 * t)..strokeCap = StrokeCap.round;
    for (var i = 0; i < 2; i++) { c.drawArc(Rect.fromCenter(center: Offset(0, 8.0 + i * 12), width: r * (1.6 - i * .4), height: 14), 0, math.pi, false, wave); }
  }
  @override
  bool shouldRepaint(LotusPainter o) => o.t != t;
}

class Splash extends StatefulWidget {
  const Splash({super.key});
  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> with SingleTickerProviderStateMixin {
  late final ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..forward();
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, __, ___) => const Home(),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child)));
    });
  }
  @override
  void dispose() { ac.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext c) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A0710), maroon, Color(0xFF7A1F2B)])),
          child: Center(
            child: AnimatedBuilder(
              animation: ac,
              builder: (_, __) {
                final t = Curves.easeOutCubic.transform(ac.value);
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 240, height: 240, child: CustomPaint(painter: LotusPainter(t))),
                  const SizedBox(height: 16),
                  Opacity(opacity: ((ac.value - .4) / .6).clamp(0, 1), child: const Text('පිරිත් පොත', style: TextStyle(color: gold, fontSize: 38, fontWeight: FontWeight.bold))),
                  Opacity(opacity: ((ac.value - .6) / .4).clamp(0, 1), child: const Padding(padding: EdgeInsets.only(top: 6), child: Text('සෙත් වේවා!', style: TextStyle(color: Colors.white70, fontSize: 16)))),
                ]);
              },
            ),
          ),
        ),
      );
}

class Item {
  final String id, name, pali, cat, time, text, meaning;
  Item(Map<String, dynamic> j) : id = j['id'], name = j['name'], pali = j['pali'], cat = j['cat'], time = j['time'], text = j['text'], meaning = j['meaning'];
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Item> all = [];
  String cat = 'සියල්ල';
  bool onlyFav = false;
  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/data/pirith.json').then((s) => setState(() => all = (jsonDecode(s) as List).map((e) => Item(e)).toList()));
  }
  @override
  Widget build(BuildContext c) {
    final cs = Theme.of(c).colorScheme;
    final cats = ['සියල්ල', ...{for (final i in all) i.cat}];
    return Scaffold(
      body: ValueListenableBuilder<Set<String>>(
        valueListenable: favs,
        builder: (_, f, __) {
          final list = all.where((i) => (cat == 'සියල්ල' || i.cat == cat) && (!onlyFav || f.contains(i.id))).toList();
          return CustomScrollView(slivers: [
            SliverAppBar(
              expandedHeight: 190, pinned: true, backgroundColor: maroon, foregroundColor: gold,
              actions: [
                IconButton(icon: Icon(onlyFav ? Icons.favorite : Icons.favorite_border), tooltip: 'ප්‍රියතම', onPressed: () => setState(() => onlyFav = !onlyFav)),
                IconButton(icon: const Icon(Icons.brightness_6), tooltip: 'තේමාව', onPressed: () {
                  themeMode.value = themeMode.value == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
                  prefs.setBool('dark', themeMode.value == ThemeMode.dark);
                }),
              ],
              flexibleSpace: FlexibleSpaceBar(
                title: const Text('පිරිත් පොත', style: TextStyle(fontWeight: FontWeight.bold)),
                background: Container(
                  decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF2A0710), maroon])),
                  child: Align(alignment: const Alignment(0, -.3), child: SizedBox(width: 110, height: 110, child: CustomPaint(painter: LotusPainter(1)))),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 58,
                child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(12, 12, 12, 6), children: [
                  for (final k in cats)
                    Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(k), selected: cat == k, onSelected: (_) => setState(() => cat = k))),
                ]),
              ),
            ),
            if (list.isEmpty)
              const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('මෙහි කිසිවක් නැත.\nහදවත අයිකනය ඔබා පිරිත් ප්‍රියතමයට එක් කරන්න.', textAlign: TextAlign.center))),
            SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final it = list[i];
                return Padding(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                  child: Material(
                    color: cs.brightness == Brightness.dark ? const Color(0xFF2A1418) : Colors.white,
                    elevation: 2, shadowColor: maroon.withOpacity(.25), borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.push(c, PageRouteBuilder(
                        transitionDuration: const Duration(milliseconds: 450),
                        pageBuilder: (_, __, ___) => Reader(it),
                        transitionsBuilder: (_, a, __, ch) => FadeTransition(opacity: a, child: SlideTransition(position: Tween(begin: const Offset(0, .06), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: Curves.easeOut)), child: ch)))),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(children: [
                          Hero(tag: 'ic_${it.id}', child: Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, gradient: const LinearGradient(colors: [maroon, Color(0xFF8A2433)])), child: const Icon(Icons.spa, color: gold))),
                          const SizedBox(width: 14),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(it.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text('${it.pali}  •  ${it.time}', style: TextStyle(fontSize: 13, color: cs.onSurface.withOpacity(.6))),
                          ])),
                          IconButton(
                            icon: Icon(f.contains(it.id) ? Icons.favorite : Icons.favorite_border, color: f.contains(it.id) ? Colors.redAccent : null),
                            onPressed: () => toggleFav(it.id)),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 30)),
          ]);
        },
      ),
    );
  }
}

void toggleFav(String id) {
  final s = {...favs.value};
  s.contains(id) ? s.remove(id) : s.add(id);
  favs.value = s;
  prefs.setStringList('favs', s.toList());
}

class Reader extends StatefulWidget {
  final Item it;
  const Reader(this.it, {super.key});
  @override
  State<Reader> createState() => _ReaderState();
}

class _ReaderState extends State<Reader> {
  double size = 22;
  bool meaning = true;
  @override
  void initState() { super.initState(); size = prefs.getDouble('size') ?? 22; }
  @override
  Widget build(BuildContext c) {
    final it = widget.it;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: maroon, foregroundColor: gold,
        title: Row(children: [Hero(tag: 'ic_${it.id}', child: const Icon(Icons.spa, color: gold)), const SizedBox(width: 10), Expanded(child: Text(it.name, overflow: TextOverflow.ellipsis))]),
        actions: [
          ValueListenableBuilder<Set<String>>(valueListenable: favs, builder: (_, f, __) => IconButton(icon: Icon(f.contains(it.id) ? Icons.favorite : Icons.favorite_border), onPressed: () => toggleFav(it.id))),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(22, 20, 22, 30), children: [
        Center(child: Text(it.pali, style: TextStyle(color: saffron, fontSize: 15, fontWeight: FontWeight.bold))),
        const SizedBox(height: 14),
        Text(it.text, textAlign: TextAlign.center, style: TextStyle(fontSize: size, height: 1.9)),
        const SizedBox(height: 22),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 300),
          crossFadeState: meaning ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          secondChild: const SizedBox(width: double.infinity),
          firstChild: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: saffron.withOpacity(.12), borderRadius: BorderRadius.circular(14), border: Border(left: BorderSide(color: saffron, width: 4))),
            child: Text(it.meaning, style: TextStyle(fontSize: size - 4, height: 1.7)),
          ),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            const Text('අ', style: TextStyle(fontSize: 14)),
            Expanded(child: Slider(min: 16, max: 36, value: size, onChanged: (v) { setState(() => size = v); prefs.setDouble('size', v); })),
            const Text('අ', style: TextStyle(fontSize: 26)),
            IconButton(tooltip: 'තේරුම', icon: Icon(meaning ? Icons.translate : Icons.translate_outlined), onPressed: () => setState(() => meaning = !meaning)),
          ]),
        ),
      ),
    );
  }
}
