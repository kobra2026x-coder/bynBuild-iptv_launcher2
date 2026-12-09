import 'dart:async';
import 'package:flutter/material.dart';
import 'data.dart';
import 'player.dart';

const kBg = Color(0xFF0B1020);
const kCard = Color(0xFF161D35);
const kAccent = Color(0xFF4F7CFF);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.i.init();
  PaintingBinding.instance.imageCache.maximumSizeBytes = 80 << 20;
  PaintingBinding.instance.imageCache.maximumSize = 300;
  runApp(const App());
  unawaited(AppState.i.load());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'IPTV',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(
            seedColor: kAccent,
            brightness: Brightness.dark,
          ),
          scaffoldBackgroundColor: kBg,
          appBarTheme: const AppBarTheme(backgroundColor: kBg),
        ),
        builder: (c, w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

// ------------------------------------------------------------ shared bits

class Tile extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap, onLongPress;
  final double radius;
  final bool autofocus;
  final Color? color;
  const Tile({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.radius = 14,
    this.autofocus = false,
    this.color,
  });
  @override
  State<Tile> createState() => _TileState();
}

class _TileState extends State<Tile> {
  bool _f = false;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(widget.radius);
    return AnimatedScale(
      scale: _f ? 1.05 : 1,
      duration: const Duration(milliseconds: 120),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        decoration: BoxDecoration(
          color: widget.color ?? kCard,
          borderRadius: r,
          border: Border.all(
            color: _f ? Colors.white : Colors.transparent,
            width: 3,
          ),
        ),
        child: ClipRRect(
          borderRadius: r,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              autofocus: widget.autofocus,
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              onFocusChange: (v) => setState(() => _f = v),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

Widget img(String url, {BoxFit fit = BoxFit.cover, IconData icon = Icons.tv}) {
  final ph = Center(child: Icon(icon, color: Colors.white24, size: 32));
  if (url.isEmpty || !url.startsWith('http')) return ph;
  final small = url.contains('image.tmdb.org')
      ? url.replaceFirst(RegExp(r'/t/p/w\d+(_and_h\d+_bestv2)?/'), '/t/p/w185/')
      : url;
  return Image.network(
    small,
    fit: fit,
    cacheWidth: 300,
    gaplessPlayback: true,
    errorBuilder: (_, __, ___) => ph,
  );
}

Future<void> openItem(BuildContext c, Item it, List<Item> ctx) async {
  if (it.kind == Kind.live) {
    final lives = ctx.where((e) => e.kind == Kind.live).toList();
    final i = lives.indexOf(it);
    AppState.i.addRecent(it);
    await Navigator.push(
      c,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          entries: [for (final e in lives) Entry.fromItem(e)],
          index: i < 0 ? 0 : i,
          live: true,
        ),
      ),
    );
  } else {
    await Navigator.push(c, MaterialPageRoute(builder: (_) => Detail(it)));
  }
}

String _two(int n) => n.toString().padLeft(2, '0');

// ------------------------------------------------------------------- Home

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final s = AppState.i;
  DateTime _now = DateTime.now();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() => _now = DateTime.now());
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _go(Widget w) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_header(), const SizedBox(height: 20), _body()],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hb(IconData i, VoidCallback f) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 8),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Tile(radius: 24, onTap: f, child: Icon(i)),
        ),
      );

  Widget _header() {
    return Row(
      children: [
        const Icon(Icons.live_tv_rounded, color: kAccent, size: 34),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('IPTV',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            if (s.active != null)
              Text(s.active!.name,
                  style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ],
        ),
        const Spacer(),
        Text('${_two(_now.hour)}:${_two(_now.minute)}',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w300)),
        const SizedBox(width: 8),
        if (s.active != null) _hb(Icons.refresh_rounded, () => s.load(force: true)),
        _hb(Icons.settings_rounded, () => _go(const Sources())),
      ],
    );
  }

  Widget _msg(IconData i, String text, String btn, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(top: 60),
        child: Center(
          child: Column(
            children: [
              Icon(i, size: 64, color: Colors.white38),
              const SizedBox(height: 16),
              Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: Colors.white70)),
              const SizedBox(height: 20),
              FilledButton(autofocus: true, onPressed: f, child: Text(btn)),
            ],
          ),
        ),
      );

  Widget _body() {
    if (s.active == null) {
      return _msg(
        Icons.playlist_add_rounded,
        'أضف رابط M3U أو حساب Xtream لتبدأ المشاهدة',
        'إضافة قائمة',
        () => _go(const Sources(autoAdd: true)),
      );
    }
    if (s.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(
          child: Column(
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('جاري تحميل القنوات...'),
            ],
          ),
        ),
      );
    }
    if (s.error != null) {
      return _msg(Icons.wifi_off_rounded, s.error!, 'إعادة المحاولة', () => s.load(force: true));
    }
    return _launcher();
  }

  Widget _tile(String label, IconData icon, String count, List<Color> colors,
      double w, double h, VoidCallback f,
      {bool auto = false}) {
    return SizedBox(
      width: w,
      height: h,
      child: Tile(
        autofocus: auto,
        onTap: f,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 36),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w700)),
                  if (count.isNotEmpty)
                    Text(count, style: const TextStyle(color: Colors.white70)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _launcher() {
    final c = s.cat;
    return LayoutBuilder(builder: (context, bc) {
      final w = bc.maxWidth;
      final n = w >= 900 ? 5 : (w >= 600 ? 3 : 2);
      const gap = 14.0;
      final tw = (w - gap * (n - 1)) / n;
      final th = (tw * 0.7).clamp(110.0, 160.0).toDouble();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              _tile('بث مباشر', Icons.live_tv_rounded, '${c.live.length} قناة',
                  const [Color(0xFF3B6CF6), Color(0xFF2A3FA8)], tw, th,
                  () => _go(const Browse(title: 'بث مباشر', kind: Kind.live)),
                  auto: true),
              _tile('أفلام', Icons.movie_rounded, '${c.movies.length} فيلم',
                  const [Color(0xFFE0457B), Color(0xFF8E2352)], tw, th,
                  () => _go(const Browse(title: 'أفلام', kind: Kind.movie))),
              _tile('مسلسلات', Icons.video_library_rounded,
                  '${c.series.length} مسلسل',
                  const [Color(0xFF8B5CF6), Color(0xFF5B2FB8)], tw, th,
                  () => _go(const Browse(title: 'مسلسلات', kind: Kind.series))),
              _tile('المفضلة', Icons.star_rounded, '${s.favs.length}',
                  const [Color(0xFFF59E0B), Color(0xFFB45309)], tw, th,
                  () => _go(const Browse(title: 'المفضلة'))),
              _tile('القوائم', Icons.dns_rounded, '${s.sources.length}',
                  const [Color(0xFF14B8A6), Color(0xFF0F766E)], tw, th,
                  () => _go(const Sources())),
            ],
          ),
          if (s.recents.isNotEmpty) ...[
            const SizedBox(height: 28),
            const Text('شوهد مؤخرًا',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SizedBox(
              height: 160,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: s.recents.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) {
                  final it = s.recents[i];
                  return SizedBox(
                    width: 190,
                    child: Tile(
                      onTap: () => openItem(context, it, s.recents),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: img(it.logo, fit: BoxFit.contain),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                            child: Text(it.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      );
    });
  }
}

// ----------------------------------------------------------------- Browse

class Browse extends StatefulWidget {
  final String title;
  final Kind? kind; // null = favorites
  const Browse({super.key, required this.title, this.kind});
  @override
  State<Browse> createState() => _BrowseState();
}

class _BrowseState extends State<Browse> {
  final s = AppState.i;
  List<Item> _all = [], _shown = [];
  List<MapEntry<String, int>> _cats = [];
  String _cat = '', _q = '';
  Timer? _deb;

  @override
  void dispose() {
    _deb?.cancel();
    super.dispose();
  }

  bool get _list => widget.kind == null || widget.kind == Kind.live;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _all = widget.kind == null ? List.of(s.favs) : s.cat.of(widget.kind!);
    final m = <String, int>{};
    for (final e in _all) {
      m[e.group] = (m[e.group] ?? 0) + 1;
    }
    _cats = [MapEntry('', _all.length), ...m.entries];
    if (_cat.isNotEmpty && !m.containsKey(_cat)) _cat = '';
    _filter();
  }

  void _filter() {
    final q = _q.toLowerCase();
    _shown = _all
        .where((e) =>
            (_cat.isEmpty || e.group == _cat) &&
            (q.isEmpty || e.name.toLowerCase().contains(q)))
        .toList();
  }

  void _pick(String k) => setState(() {
        _cat = k;
        _filter();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: LayoutBuilder(builder: (context, bc) {
          final wide = bc.maxWidth >= 800;
          final content = Column(
            children: [_search(), Expanded(child: _grid())],
          );
          if (wide) {
            return Row(
              children: [
                SizedBox(width: 250, child: _catList()),
                Expanded(child: content),
              ],
            );
          }
          return Column(
            children: [
              SizedBox(height: 52, child: _catBar()),
              Expanded(child: content),
            ],
          );
        }),
      ),
    );
  }

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: TextField(
          onChanged: (v) {
            _deb?.cancel();
            _deb = Timer(const Duration(milliseconds: 300), () {
              if (!mounted) return;
              setState(() {
                _q = v.trim();
                _filter();
              });
            });
          },
          decoration: InputDecoration(
            hintText: 'بحث...',
            prefixIcon: const Icon(Icons.search_rounded),
            filled: true,
            fillColor: kCard,
            isDense: true,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      );

  Widget _catList() => ListView.builder(
        padding: const EdgeInsets.all(8),
        itemCount: _cats.length,
        itemBuilder: (_, i) {
          final e = _cats[i];
          final sel = e.key == _cat;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Tile(
              color: sel ? kAccent.withOpacity(.4) : kCard,
              onTap: () => _pick(e.key),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(e.key.isEmpty ? 'الكل' : e.key,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    Text('${e.value}',
                        style:
                            const TextStyle(color: Colors.white54, fontSize: 12)),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _catBar() => ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(8),
        itemCount: _cats.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = _cats[i];
          return Tile(
            radius: 20,
            color: e.key == _cat ? kAccent.withOpacity(.5) : kCard,
            onTap: () => _pick(e.key),
            child: Center(
              widthFactor: 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Text(e.key.isEmpty ? 'الكل' : e.key,
                    style: const TextStyle(fontSize: 13)),
              ),
            ),
          );
        },
      );

  Widget _grid() {
    if (_shown.isEmpty) {
      return Center(
        child: Text(
          widget.kind == null ? 'لا توجد عناصر في المفضلة' : 'لا توجد نتائج',
          style: const TextStyle(color: Colors.white54),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: _list
          ? const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 340,
              mainAxisExtent: 72,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            )
          : const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 160,
              childAspectRatio: 0.58,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
      itemCount: _shown.length,
      itemBuilder: (_, i) => _card(_shown[i]),
    );
  }

  Widget _card(Item it) {
    Future<void> open() async {
      await openItem(context, it, _shown);
      if (!mounted) return;
      setState(() {
        if (widget.kind == null) _load();
      });
    }

    void fav() => setState(() {
          s.toggleFav(it);
          if (widget.kind == null) _load();
        });

    if (_list) {
      return Tile(
        onTap: open,
        onLongPress: fav,
        child: Row(
          children: [
            SizedBox(
              width: 70,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: img(it.logo,
                    fit: BoxFit.contain,
                    icon: it.kind == Kind.live ? Icons.tv : Icons.movie),
              ),
            ),
            Expanded(
              child: Text(it.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14)),
            ),
            if (s.isFav(it))
              const Padding(
                padding: EdgeInsets.all(8),
                child: Icon(Icons.star_rounded, color: Colors.amber, size: 20),
              ),
          ],
        ),
      );
    }
    return Tile(
      onTap: open,
      onLongPress: fav,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: img(it.logo, icon: Icons.movie)),
          Padding(
            padding: const EdgeInsets.all(6),
            child: Text(it.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- Detail

class Detail extends StatefulWidget {
  final Item item;
  const Detail(this.item, {super.key});
  @override
  State<Detail> createState() => _DetailState();
}

class _DetailState extends State<Detail> {
  final s = AppState.i;
  List<Ep>? _eps;
  String? _err;
  int _season = 1;

  Item get it => widget.item;

  @override
  void initState() {
    super.initState();
    if (it.kind == Kind.series) {
      if (it.eps != null && it.eps!.isNotEmpty) {
        _set(it.eps!);
      } else {
        _fetch();
      }
    }
  }

  void _set(List<Ep> e) {
    _eps = e;
    if (e.isNotEmpty) _season = e.first.season;
  }

  Future<void> _fetch() async {
    try {
      final src = s.active;
      if (src == null || it.sid == null) throw 'لا توجد بيانات للمسلسل';
      final e = await xtreamEpisodes(src, it.sid!);
      if (!mounted) return;
      setState(() => _set(e));
    } catch (e) {
      if (mounted) {
        setState(() => _err = e is String ? e : 'تعذّر تحميل الحلقات');
      }
    }
  }

  void _playMovie() {
    s.addRecent(it);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          entries: [Entry(it.name, it.url, it)],
          index: 0,
          live: false,
        ),
      ),
    );
  }

  void _playEps(List<Ep> list, int i) {
    s.addRecent(it);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          entries: [
            for (final e in list) Entry('${it.name} - ${e.title}', e.url, it),
          ],
          index: i,
          live: false,
        ),
      ),
    );
  }

  Widget _epTile(List<Ep> list, int i) {
    final e = list[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Tile(
        onTap: () => _playEps(list, i),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Row(
            children: [
              SizedBox(
                width: 40,
                child: Text('${e.num}',
                    style: const TextStyle(
                        color: kAccent, fontWeight: FontWeight.w700)),
              ),
              Expanded(
                child: Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              const Icon(Icons.play_arrow_rounded),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final eps = _eps;
    final seasons = eps == null
        ? <int>[]
        : (eps.map((e) => e.season).toSet().toList()..sort());
    final cur = eps?.where((e) => e.season == _season).toList() ?? <Ep>[];
    final isSeries = it.kind == Kind.series;

    return Scaffold(
      appBar: AppBar(
        title: Text(it.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 120,
                  height: 180,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: img(it.logo, icon: Icons.movie),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(it.name,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text(it.group,
                          style: const TextStyle(color: Colors.white54)),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          if (!isSeries)
                            FilledButton.icon(
                              autofocus: true,
                              onPressed: _playMovie,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('تشغيل'),
                            ),
                          if (isSeries && cur.isNotEmpty)
                            FilledButton.icon(
                              autofocus: true,
                              onPressed: () => _playEps(cur, 0),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('ابدأ المشاهدة'),
                            ),
                          OutlinedButton.icon(
                            onPressed: () => setState(() => s.toggleFav(it)),
                            icon: Icon(s.isFav(it)
                                ? Icons.star_rounded
                                : Icons.star_border_rounded),
                            label: Text(s.isFav(it) ? 'في المفضلة' : 'أضف للمفضلة'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (isSeries) ...[
              const SizedBox(height: 20),
              if (_err != null)
                Column(
                  children: [
                    Text(_err!,
                        style: const TextStyle(color: Colors.redAccent)),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () {
                        setState(() => _err = null);
                        _fetch();
                      },
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                )
              else if (eps == null)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (seasons.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final se in seasons)
                          ChoiceChip(
                            label: Text('الموسم $se'),
                            selected: se == _season,
                            onSelected: (_) => setState(() => _season = se),
                          ),
                      ],
                    ),
                  ),
                for (var i = 0; i < cur.length; i++) _epTile(cur, i),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Sources

class Sources extends StatefulWidget {
  final bool autoAdd;
  const Sources({super.key, this.autoAdd = false});
  @override
  State<Sources> createState() => _SourcesState();
}

class _SourcesState extends State<Sources> {
  final s = AppState.i;

  @override
  void initState() {
    super.initState();
    if (widget.autoAdd) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _add();
      });
    }
  }

  Future<void> _add() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => const AddDialog(),
    );
    if (ok == true && mounted && widget.autoAdd) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('القوائم')),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              FilledButton.icon(
                autofocus: true,
                onPressed: _add,
                icon: const Icon(Icons.add_rounded),
                label: const Text('إضافة قائمة M3U / Xtream'),
              ),
              const SizedBox(height: 14),
              if (s.sources.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(
                    child: Text('لا توجد قوائم بعد',
                        style: TextStyle(color: Colors.white54)),
                  ),
                ),
              for (final x in s.sources)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 64,
                          child: Tile(
                            onTap: () {
                              s.select(x);
                              Navigator.pop(context);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              child: Row(
                                children: [
                                  Icon(
                                    x.id == s.active?.id
                                        ? Icons.check_circle_rounded
                                        : Icons.circle_outlined,
                                    color: x.id == s.active?.id
                                        ? kAccent
                                        : Colors.white38,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(x.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis),
                                        Text(
                                          x.type == 'xtream'
                                              ? 'Xtream • ${x.user}'
                                              : 'M3U',
                                          style: const TextStyle(
                                              color: Colors.white54,
                                              fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 56,
                        height: 56,
                        child: Tile(
                          radius: 28,
                          onTap: () => s.remove(x),
                          child: const Icon(Icons.delete_outline_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddDialog extends StatefulWidget {
  const AddDialog({super.key});
  @override
  State<AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<AddDialog> {
  String _type = 'xtream';
  final _n = TextEditingController(),
      _u = TextEditingController(),
      _us = TextEditingController(),
      _p = TextEditingController();
  bool _busy = false;
  String? _err;

  @override
  void dispose() {
    for (final c in [_n, _u, _us, _p]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _go() async {
    final url = _u.text.trim();
    if (url.isEmpty ||
        (_type == 'xtream' &&
            (_us.text.trim().isEmpty || _p.text.trim().isEmpty))) {
      setState(() => _err = 'املأ كل الحقول المطلوبة');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final host =
        Uri.tryParse(url.startsWith('http') ? url : 'http://$url')?.host ?? '';
    final name = _n.text.trim().isNotEmpty
        ? _n.text.trim()
        : (host.isEmpty ? 'قائمتي' : host);
    final src = Source(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      type: _type,
      url: url,
      user: _us.text.trim(),
      pass: _p.text.trim(),
    );
    try {
      await AppState.i.add(src);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _err = e is String ? e : 'تعذّر تحميل القائمة. تحقق من البيانات';
        });
      }
    }
  }

  Widget _f(TextEditingController c, String label, {bool ltr = true}) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: c,
          textDirection: ltr ? TextDirection.ltr : null,
          decoration: InputDecoration(
            labelText: label,
            border: const OutlineInputBorder(),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: kCard,
      title: const Text('إضافة قائمة'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'xtream', label: Text('Xtream')),
                  ButtonSegment(value: 'm3u', label: Text('رابط M3U')),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
              _f(_n, 'الاسم (اختياري)', ltr: false),
              _f(_u, _type == 'xtream' ? 'رابط السيرفر http://host:port' : 'رابط M3U'),
              if (_type == 'xtream') ...[
                _f(_us, 'اسم المستخدم'),
                _f(_p, 'كلمة المرور'),
              ],
              if (_err != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_err!,
                      style: const TextStyle(color: Colors.redAccent)),
                ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: LinearProgressIndicator(),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _busy ? null : _go,
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}
