import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'defaults.dart';

enum Kind { live, movie, series }

class Ep {
  final String title, url;
  final int season, num;
  const Ep(this.title, this.url, this.season, this.num);
  Map<String, dynamic> toJson() => {'t': title, 'u': url, 's': season, 'n': num};
  factory Ep.fromJson(Map j) => Ep(j['t'], j['u'], j['s'], j['n']);
}

class Item {
  final Kind kind;
  final String name, url, logo, group;
  final String? sid;
  final List<Ep>? eps;
  const Item({
    required this.kind,
    required this.name,
    this.url = '',
    this.logo = '',
    this.group = 'أخرى',
    this.sid,
    this.eps,
  });

  String get key => '${kind.name}:${url.isNotEmpty ? url : (sid ?? name)}';

  Map<String, dynamic> toJson() => {
        'k': kind.index,
        'n': name,
        'u': url,
        'l': logo,
        'g': group,
        'sid': sid,
        'e': eps?.map((e) => e.toJson()).toList(),
      };

  factory Item.fromJson(Map j) => Item(
        kind: Kind.values[j['k']],
        name: j['n'],
        url: j['u'],
        logo: j['l'],
        group: j['g'],
        sid: j['sid'],
        eps: (j['e'] as List?)?.map((e) => Ep.fromJson(e as Map)).toList(),
      );
}

class Source {
  final String id, name, type, url, user, pass;
  const Source({
    required this.id,
    required this.name,
    required this.type,
    required this.url,
    this.user = '',
    this.pass = '',
  });
  Map<String, dynamic> toJson() =>
      {'id': id, 'n': name, 't': type, 'u': url, 'us': user, 'p': pass};
  factory Source.fromJson(Map j) => Source(
        id: j['id'],
        name: j['n'],
        type: j['t'],
        url: j['u'],
        user: j['us'] ?? '',
        pass: j['p'] ?? '',
      );
}

class Catalog {
  final List<Item> live, movies, series;
  const Catalog(this.live, this.movies, this.series);
  static const empty = Catalog([], [], []);
  List<Item> of(Kind k) =>
      k == Kind.live ? live : (k == Kind.movie ? movies : series);
}

// ---------------------------------------------------------------- network

const _ua = {'User-Agent': 'VLC/3.0.20 LibVLC/3.0.20'};

Future<String> _get(String url) async {
  try {
    final r = await http
        .get(Uri.parse(url), headers: _ua)
        .timeout(const Duration(seconds: 60));
    if (r.statusCode != 200) throw 'رد الخادم بخطأ (${r.statusCode})';
    return utf8.decode(r.bodyBytes, allowMalformed: true);
  } on SocketException {
    throw 'تعذّر الاتصال. تحقق من الإنترنت ومن صحة الرابط';
  } on TimeoutException {
    throw 'انتهت مهلة الاتصال بالخادم';
  } on HandshakeException {
    throw 'فشل الاتصال الآمن (SSL) مع الخادم';
  } on FormatException {
    throw 'الرابط غير صالح';
  } on http.ClientException {
    throw 'تعذّر الاتصال بالخادم';
  }
}

dynamic _json(String s) => jsonDecode(s);

String _s(dynamic v) => v == null ? '' : '$v';

// -------------------------------------------------------------------- M3U

class _Show {
  final String name, group;
  String logo;
  final List<Ep> eps = [];
  _Show(this.name, this.logo, this.group);
}

Catalog _parseM3u(String text) {
  final attr = RegExp(r'([\w-]+)="([^"]*)"');
  final se = RegExp(r'^(.*?)[\s._\-]*S(\d{1,3})[\s._\-]*E(\d{1,4})',
      caseSensitive: false);
  final mv = RegExp(r'movie|vod|cinema|افلام|أفلام|فيلم', caseSensitive: false);
  final sr = RegExp(r'series|مسلسل', caseSensitive: false);
  final file = RegExp(r'\.(mp4|mkv|avi)(\?|$)');

  final live = <Item>[], movies = <Item>[];
  final shows = <String, _Show>{};
  String? name;
  var logo = '', group = '';

  for (final raw in LineSplitter.split(text)) {
    final l = raw.trim();
    if (l.isEmpty) continue;
    if (l.startsWith('#EXTINF')) {
      final a = {
        for (final m in attr.allMatches(l)) m[1]!.toLowerCase(): m[2]!,
      };
      final c = l.lastIndexOf(',');
      var n = c >= 0 ? l.substring(c + 1).trim() : '';
      if (n.isEmpty) n = a['tvg-name'] ?? '';
      name = n.isEmpty ? 'بدون اسم' : n;
      logo = a['tvg-logo'] ?? '';
      group = a['group-title'] ?? '';
    } else if (l.startsWith('#EXTGRP:')) {
      group = l.substring(8).trim();
    } else if (!l.startsWith('#') && name != null) {
      final n = name;
      name = null;
      if (!l.startsWith('http')) continue;
      final lu = l.toLowerCase();
      final g = group.isEmpty ? 'أخرى' : group;
      final m = se.firstMatch(n);
      if (lu.contains('/series/') || m != null || sr.hasMatch(g)) {
        final title =
            (m != null && m[1]!.trim().isNotEmpty) ? m[1]!.trim() : n;
        final sh = shows.putIfAbsent(title, () => _Show(title, logo, g));
        final season = m != null ? int.parse(m[2]!) : 1;
        final num = m != null ? int.parse(m[3]!) : sh.eps.length + 1;
        sh.eps.add(Ep(n, l, season, num));
        if (sh.logo.isEmpty) sh.logo = logo;
      } else if (lu.contains('/movie/') || mv.hasMatch(g) || file.hasMatch(lu)) {
        movies.add(Item(kind: Kind.movie, name: n, url: l, logo: logo, group: g));
      } else {
        live.add(Item(kind: Kind.live, name: n, url: l, logo: logo, group: g));
      }
    }
  }

  int cmp(Ep a, Ep b) =>
      a.season != b.season ? a.season.compareTo(b.season) : a.num.compareTo(b.num);

  final series = [
    for (final sh in shows.values)
      Item(
        kind: Kind.series,
        name: sh.name,
        logo: sh.logo,
        group: sh.group,
        eps: (sh.eps..sort(cmp)),
      ),
  ];
  return Catalog(live, movies, series);
}

Future<Catalog> loadM3u(Source s) async {
  final t = await _get(s.url.trim());
  if (!t.contains('#EXTINF')) throw 'الرابط لا يحتوي على قائمة M3U صالحة';
  final c = await compute(_parseM3u, t);
  if (c.live.isEmpty && c.movies.isEmpty && c.series.isEmpty) {
    throw 'القائمة فارغة';
  }
  return c;
}

// ----------------------------------------------------------------- Xtream

String _base(String u) {
  var s = u.trim();
  if (!s.startsWith('http')) s = 'http://$s';
  s = s.replaceAll(RegExp(r'/(player_api|get)\.php.*$'), '');
  return s.replaceAll(RegExp(r'/+$'), '');
}

Future<Catalog> loadXtream(Source s) async {
  final b = _base(s.url);
  final u = Uri.encodeComponent(s.user), p = Uri.encodeComponent(s.pass);
  final root = '$b/player_api.php?username=$u&password=$p';

  final auth = await compute(_json, await _get(root));
  if (auth is! Map ||
      auth['user_info'] is! Map ||
      '${auth['user_info']['auth']}' != '1') {
    throw 'بيانات الاشتراك غير صحيحة أو منتهية';
  }

  Future<List> list(String a, {bool must = false}) async {
    try {
      final d = await compute(_json, await _get('$root&action=$a'));
      return d is List ? d : [];
    } catch (_) {
      if (must) rethrow;
      return [];
    }
  }

  final r = await Future.wait([
    list('get_live_categories'),
    list('get_live_streams'),
    list('get_vod_categories'),
    list('get_vod_streams'),
    list('get_series_categories'),
    list('get_series'),
  ]);

  Map<String, String> cats(List l) => {
        for (final c in l)
          if (c is Map) _s(c['category_id']): _s(c['category_name']),
      };
  final lc = cats(r[0]), vc = cats(r[2]), sc = cats(r[4]);

  final live = [
    for (final x in r[1])
      if (x is Map)
        Item(
          kind: Kind.live,
          name: _s(x['name']),
          url: '$b/live/$u/$p/${_s(x['stream_id'])}.m3u8',
          logo: _s(x['stream_icon']),
          group: lc[_s(x['category_id'])] ?? 'أخرى',
        ),
  ];
  final movies = [
    for (final x in r[3])
      if (x is Map)
        Item(
          kind: Kind.movie,
          name: _s(x['name']),
          url:
              '$b/movie/$u/$p/${_s(x['stream_id'])}.${_s(x['container_extension']).isEmpty ? 'mp4' : _s(x['container_extension'])}',
          logo: _s(x['stream_icon']),
          group: vc[_s(x['category_id'])] ?? 'أخرى',
        ),
  ];
  final series = [
    for (final x in r[5])
      if (x is Map)
        Item(
          kind: Kind.series,
          name: _s(x['name']),
          sid: _s(x['series_id']),
          logo: _s(x['cover']),
          group: sc[_s(x['category_id'])] ?? 'أخرى',
        ),
  ];
  if (live.isEmpty && movies.isEmpty && series.isEmpty) {
    throw 'تعذّر جلب المحتوى من الخادم';
  }
  return Catalog(live, movies, series);
}

Future<List<Ep>> xtreamEpisodes(Source s, String sid) async {
  final b = _base(s.url);
  final u = Uri.encodeComponent(s.user), p = Uri.encodeComponent(s.pass);
  final d = await compute(
      _json,
      await _get(
          '$b/player_api.php?username=$u&password=$p&action=get_series_info&series_id=$sid'));
  final out = <Ep>[];

  void add(dynamic season, dynamic l) {
    if (l is! List) return;
    for (final x in l) {
      if (x is! Map) continue;
      final ext =
          _s(x['container_extension']).isEmpty ? 'mp4' : _s(x['container_extension']);
      final n = int.tryParse(_s(x['episode_num'])) ?? out.length + 1;
      final title = _s(x['title']).isEmpty ? 'الحلقة $n' : _s(x['title']);
      out.add(Ep(
        title,
        '$b/series/$u/$p/${_s(x['id'])}.$ext',
        int.tryParse(_s(season)) ?? int.tryParse(_s(x['season'])) ?? 1,
        n,
      ));
    }
  }

  if (d is Map && d['episodes'] != null) {
    final e = d['episodes'];
    if (e is Map) {
      e.forEach(add);
    } else if (e is List) {
      for (var i = 0; i < e.length; i++) {
        add(i + 1, e[i]);
      }
    }
  }
  out.sort((a, b) =>
      a.season != b.season ? a.season.compareTo(b.season) : a.num.compareTo(b.num));
  if (out.isEmpty) throw 'لا توجد حلقات لهذا المسلسل';
  return out;
}


// ------------------------------------------------------------------ cache

List<int> _encodeCat(Catalog c) {
  final g = <String, int>{};
  List<dynamic> enc(List<Item> l) => [
        for (final e in l)
          [
            e.name,
            e.url,
            e.logo,
            g.putIfAbsent(e.group, () => g.length),
            e.sid,
            e.eps?.map((x) => [x.title, x.url, x.season, x.num]).toList(),
          ],
      ];
  final live = enc(c.live), movies = enc(c.movies), series = enc(c.series);
  return gzip.encode(utf8.encode(jsonEncode(
      {'g': g.keys.toList(), 'l': live, 'm': movies, 's': series})));
}

Catalog _decodeCat(List<int> b) {
  final j = jsonDecode(utf8.decode(gzip.decode(b))) as Map;
  final g = (j['g'] as List).cast<String>();
  List<Item> dec(List l, Kind k) => [
        for (final r in l)
          Item(
            kind: k,
            name: r[0],
            url: r[1],
            logo: r[2],
            group: g[r[3]],
            sid: r[4],
            eps: r[5] == null
                ? null
                : [for (final x in r[5]) Ep(x[0], x[1], x[2], x[3])],
          ),
      ];
  return Catalog(dec(j['l'], Kind.live), dec(j['m'], Kind.movie),
      dec(j['s'], Kind.series));
}

File _cf(String id) => File('${Directory.systemTemp.path}/cat_$id.gz');

Future<Catalog?> readCache(String id) async {
  try {
    final f = _cf(id);
    if (!await f.exists()) return null;
    return await compute(_decodeCat, await f.readAsBytes());
  } catch (_) {
    return null;
  }
}

Future<void> writeCache(String id, Catalog c) async {
  try {
    await _cf(id).writeAsBytes(await compute(_encodeCat, c), flush: true);
  } catch (_) {}
}

Future<Duration?> cacheAge(String id) async {
  try {
    return DateTime.now().difference(await _cf(id).lastModified());
  } catch (_) {
    return null;
  }
}

Future<void> deleteCache(String id) async {
  try {
    await _cf(id).delete();
  } catch (_) {}
}

String xtreamM3uUrl(Source s) =>
    '${_base(s.url)}/get.php?username=${Uri.encodeComponent(s.user)}&password=${Uri.encodeComponent(s.pass)}&type=m3u_plus&output=ts';

// -------------------------------------------------------------- app state

class AppState extends ChangeNotifier {
  AppState._();
  static final i = AppState._();

  late SharedPreferences _p;
  List<Source> sources = [];
  Source? active;
  Catalog cat = Catalog.empty;
  bool loading = false;
  String? error;
  List<Item> favs = [], recents = [];
  int _gen = 0;

  List<Map> _read(String k) {
    try {
      return (jsonDecode(_p.getString(k) ?? '[]') as List).cast<Map>();
    } catch (_) {
      return [];
    }
  }

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    sources = _read('sources').map(Source.fromJson).toList();
    favs = _read('favs').map(Item.fromJson).toList();
    recents = _read('recents').map(Item.fromJson).toList();
    if (sources.isEmpty && !(_p.getBool('seeded') ?? false)) {
      sources = [kDefaultSource];
      await _p.setBool('seeded', true);
      await _p.setString('sources', jsonEncode([kDefaultSource.toJson()]));
    }
    final id = _p.getString('active');
    active = sources.where((s) => s.id == id).firstOrNull ??
        (sources.isNotEmpty ? sources.first : null);
    loading = active != null;
  }

  void _save() {
    _p.setString('sources', jsonEncode(sources.map((e) => e.toJson()).toList()));
    _p.setString('favs', jsonEncode(favs.map((e) => e.toJson()).toList()));
    _p.setString('recents', jsonEncode(recents.map((e) => e.toJson()).toList()));
    if (active != null) _p.setString('active', active!.id);
  }

  Future<Catalog> _fetch(Source s) async {
    Catalog c;
    if (s.type == 'xtream') {
      try {
        c = await loadXtream(s);
      } catch (e) {
        if (e is String && e.startsWith('بيانات الاشتراك')) rethrow;
        try {
          c = await loadM3u(Source(
              id: s.id, name: s.name, type: 'm3u', url: xtreamM3uUrl(s)));
        } catch (_) {
          throw e;
        }
      }
    } else {
      c = await loadM3u(s);
    }
    if (s.id == kDefaultSource.id) {
      c = Catalog([...c.live, ...kExtraLive], c.movies, c.series);
    }
    return c;
  }

  Future<void> load({bool force = false}) async {
    final s = active;
    if (s == null) return;
    final g = ++_gen;
    error = null;
    Catalog? cached;
    if (!force) cached = await readCache(s.id);
    if (g != _gen) return;
    if (cached != null) {
      cat = cached;
      loading = false;
      notifyListeners();
      final age = await cacheAge(s.id);
      if (g != _gen) return;
      if (age != null && age < const Duration(hours: 6)) return;
    } else {
      cat = Catalog.empty;
      loading = true;
      notifyListeners();
    }
    try {
      final c = await _fetch(s);
      if (g != _gen) return;
      cat = c;
      unawaited(writeCache(s.id, c));
    } catch (e) {
      if (g != _gen) return;
      if (cached == null) {
        error = e is String ? e : 'حدث خطأ غير متوقع أثناء تحميل القائمة';
      }
    }
    loading = false;
    notifyListeners();
  }

  /// Throws a String message if the source can't be loaded.
  Future<void> add(Source s) async {
    final c = await _fetch(s);
    _gen++;
    sources.add(s);
    active = s;
    cat = c;
    error = null;
    loading = false;
    unawaited(writeCache(s.id, c));
    _save();
    notifyListeners();
  }

  void select(Source s) {
    active = s;
    _save();
    load();
  }

  void remove(Source s) {
    sources.removeWhere((e) => e.id == s.id);
    unawaited(deleteCache(s.id));
    if (active?.id == s.id) {
      _gen++;
      active = sources.isNotEmpty ? sources.first : null;
      cat = Catalog.empty;
      error = null;
      loading = false;
      if (active != null) load();
    }
    _save();
    notifyListeners();
  }

  bool isFav(Item it) => favs.any((e) => e.key == it.key);

  void toggleFav(Item it) {
    if (isFav(it)) {
      favs.removeWhere((e) => e.key == it.key);
    } else {
      favs.insert(0, it);
    }
    _save();
    notifyListeners();
  }

  void addRecent(Item it) {
    recents.removeWhere((e) => e.key == it.key);
    recents.insert(0, it);
    if (recents.length > 20) recents = recents.sublist(0, 20);
    _save();
    notifyListeners();
  }
}
