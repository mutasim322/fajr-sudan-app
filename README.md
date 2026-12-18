import 'dart:convert';
import 'dart:math' show min;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:flutter_animate/flutter_animate.dart';

const Color kRed = Color(0xFFB71C1C);
const String kHome = 'الرئيسية';
const String kCommunity = 'قضايا المجتمع';
const List<String> kTabs = [
  kHome,
  'محلية',
  'اقتصاد',
  'تحقيقات',
  'رياضة',
  'صحة',
  'عالمية',
  'منوعات',
  'اعمدة الرأي',
  kCommunity, // آخر تبويب من جهة الشمال
];

class City {
  final String name;
  final double lat;
  final double lon;
  const City(this.name, this.lat, this.lon);
}

const List<City> kCities = [
  City('الخرطوم', 15.5007, 32.5599),
  City('أمدرمان', 15.6445, 32.4777),
  City('بورتسودان', 19.6158, 37.2164),
  City('كسلا', 15.4507, 36.4040),
  City('القضارف', 14.0348, 35.3834),
  City('ود مدني', 14.4012, 33.5199),
  City('سنار', 13.5489, 33.6000),
  City('سنجة', 13.1500, 33.9333),
  City('الدمازين', 11.7891, 34.3592),
  City('كوستي', 13.1629, 32.6634),
  City('ربك', 13.1833, 32.7333),
  City('الدويم', 13.9833, 32.3167),
  City('الأبيض', 13.1833, 30.2167),
  City('كادقلي', 11.0167, 29.7167),
  City('الفاشر', 13.6279, 25.3494),
  City('نيالا', 12.0500, 24.8807),
  City('الضعين', 11.4617, 26.1267),
  City('الجنينة', 13.4500, 22.4500),
  City('شندي', 16.6833, 33.4333),
  City('عطبرة', 17.7000, 33.9833),
  City('دنقلا', 19.1653, 30.4796),
  City('حلفا', 21.8000, 31.3500),
];

String decode(String s) {
  var t = s.replaceAllMapped(
      RegExp(r'&#(\d+);'), (m) => String.fromCharCode(int.parse(m[1]!)));
  t = t.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'),
      (m) => String.fromCharCode(int.parse(m[1]!, radix: 16)));
  return t
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&hellip;', '…');
}

String strip(String s) => decode(s.replaceAll(RegExp(r'<[^>]*>'), ' '))
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

String norm(String s) =>
    s.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll(RegExp(r'\s+'), ' ').trim();

String fmtDate(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return '';
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
}

String wIcon(int c) {
  if (c == 0) return '☀️';
  if (c <= 2) return '⛅';
  if (c == 3) return '☁️';
  if (c == 45 || c == 48) return '🌫️';
  if (c >= 51 && c <= 67) return '🌧️';
  if (c >= 71 && c <= 77) return '❄️';
  if (c >= 80 && c <= 82) return '🌦️';
  if (c >= 95) return '⛈️';
  return '🌡️';
}

class Post {
  final int id;
  final String title;
  final String excerpt;
  final String content;
  final String date;
  final String? image;

  Post(this.id, this.title, this.excerpt, this.content, this.date, this.image);

  factory Post.fromJson(Map<String, dynamic> j) {
    String? img;
    final emb = j['_embedded'];
    if (emb is Map) {
      final fm = emb['wp:featuredmedia'];
      if (fm is List && fm.isNotEmpty && fm[0] is Map) {
        img = (fm[0] as Map)['source_url'] as String?;
      }
    }
    final content = (j['content']?['rendered'] ?? '') as String;
    if (img == null) {
      final m = RegExp(r'<img[^>]+src="([^"]+)"').firstMatch(content);
      img = m?.group(1);
    }
    return Post(
      j['id'] as int,
      decode((j['title']?['rendered'] ?? '') as String),
      strip((j['excerpt']?['rendered'] ?? '') as String),
      content,
      (j['date'] ?? '') as String,
      img,
    );
  }
}

class Api {
  static Map<String, int>? _cats;

  static Future<Map<String, int>> categories() async {
    if (_cats != null) return _cats!;
    final r = await http
        .get(Uri.parse(
            'https://www.fajrsudannews.com/wp-json/wp/v2/categories?per_page=100&_fields=id,name'))
        .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) throw Exception('categories ${r.statusCode}');
    final list = jsonDecode(r.body) as List;
    final m = <String, int>{};
    for (final c in list) {
      m[norm(decode(c['name'] as String))] = c['id'] as int;
    }
    _cats = m;
    return m;
  }

  static Future<List<Post>> posts(String tab, int page) async {
    final cats = await categories();
    final community = cats[norm(kCommunity)];
    final q = <String, String>{
      'per_page': '10',
      'page': '$page',
      '_embed': 'wp:featuredmedia',
    };
    if (tab == kCommunity) {
      if (community == null) return [];
      q['categories'] = '$community';
    } else {
      if (tab != kHome) {
        final id = cats[norm(tab)];
        if (id == null) return [];
        q['categories'] = '$id';
      }
      // مواضيع قضايا المجتمع لا تظهر في أي قسم آخر
      if (community != null) q['categories_exclude'] = '$community';
    }
    final uri = Uri.https('www.fajrsudannews.com', '/wp-json/wp/v2/posts', q);
    final r = await http.get(uri).timeout(const Duration(seconds: 25));
    if (r.statusCode == 400) return []; // تجاوزنا آخر صفحة
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    final list = jsonDecode(r.body) as List;
    return list.map((e) => Post.fromJson(e as Map<String, dynamic>)).toList();
  }
}

void main() => runApp(const FajrApp());

class FajrApp extends StatelessWidget {
  const FajrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'فجر السودان',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: kRed,
        scaffoldBackgroundColor: const Color(0xFFF3F3F3),
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  late final TabController tc =
      TabController(length: kTabs.length, vsync: this);

  @override
  void dispose() {
    tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kRed,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
        title: const Text('فجر السودان',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22)),
      ),
      body: Column(
        children: [
          const WeatherBar(),
          Material(
            color: Colors.white,
            elevation: 1,
            child: TabBar(
              controller: tc,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: kRed,
              unselectedLabelColor: Colors.black54,
              indicatorColor: kRed,
              labelStyle:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              tabs: kTabs.map((t) => Tab(text: t)).toList(),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: tc,
              children: kTabs.map((t) => PostList(tab: t)).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class WeatherBar extends StatefulWidget {
  const WeatherBar({super.key});

  @override
  State<WeatherBar> createState() => _WeatherBarState();
}

class _WeatherBarState extends State<WeatherBar> {
  List<Map<String, dynamic>>? data;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final lats = kCities.map((c) => c.lat).join(',');
      final lons = kCities.map((c) => c.lon).join(',');
      final uri = Uri.parse(
          'https://api.open-meteo.com/v1/forecast?latitude=$lats&longitude=$lons&current=temperature_2m,weather_code&timezone=auto');
      final r = await http.get(uri).timeout(const Duration(seconds: 25));
      final j = jsonDecode(r.body);
      final list = j is List ? j : [j];
      if (!mounted) return;
      setState(() {
        data = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    const white = TextStyle(color: Colors.white);
    return Container(
      height: 76,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            colors: [Color(0xFF1565C0), Color(0xFF42A5F5)]),
      ),
      child: data == null
          ? Center(
              child: failed
                  ? InkWell(
                      onTap: () {
                        setState(() => failed = false);
                        load();
                      },
                      child: const Text('تعذّر تحميل الطقس - اضغط للمحاولة',
                          style: white),
                    )
                  : const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white)),
            )
          : ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              itemCount: min(data!.length, kCities.length),
              itemBuilder: (c, i) {
                final cur = data![i]['current'];
                final t = cur is Map
                    ? (cur['temperature_2m'] as num?)?.round()
                    : null;
                final code =
                    cur is Map ? (cur['weather_code'] as num?)?.toInt() : null;
                return Container(
                  width: 88,
                  margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(kCities[i].name,
                          style: white.copyWith(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 2),
                      Text('${code == null ? '' : wIcon(code)} ${t ?? '--'}°',
                          style: white.copyWith(fontSize: 16)),
                    ],
                  ),
                )
                    .animate()
                    .fadeIn(delay: (i * 50).ms, duration: 400.ms)
                    .slideX(begin: 0.3, end: 0);
              },
            ),
    );
  }
}

class PostList extends StatefulWidget {
  final String tab;
  const PostList({super.key, required this.tab});

  @override
  State<PostList> createState() => _PostListState();
}

class _PostListState extends State<PostList>
    with AutomaticKeepAliveClientMixin {
  final List<Post> items = [];
  final ScrollController sc = ScrollController();
  int page = 1;
  bool loading = false;
  bool done = false;
  String? error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    sc.addListener(() {
      if (sc.hasClients &&
          sc.position.pixels > sc.position.maxScrollExtent - 600) {
        load();
      }
    });
    load();
  }

  @override
  void dispose() {
    sc.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (loading || done) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final got = await Api.posts(widget.tab, page);
      if (!mounted) return;
      setState(() {
        items.addAll(got);
        page++;
        if (got.length < 10) done = true;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'تعذّر تحميل الأخبار، تحقق من الاتصال بالإنترنت';
        loading = false;
      });
    }
  }

  Future<void> refresh() async {
    setState(() {
      items.clear();
      page = 1;
      done = false;
      error = null;
      loading = false;
    });
    await load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (items.isEmpty && loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (items.isEmpty && error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(error!),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: load, child: const Text('إعادة المحاولة')),
          ],
        ),
      );
    }
    if (items.isEmpty && done) {
      return const Center(child: Text('لا توجد مواضيع في هذا القسم'));
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        controller: sc,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: items.length + 1,
        itemBuilder: (c, i) {
          if (i == items.length) {
            if (loading) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (error != null) {
              return Center(
                child: TextButton(
                    onPressed: load, child: const Text('تعذّر التحميل - أعد المحاولة')),
              );
            }
            return const SizedBox(height: 20);
          }
          return PostCard(
            key: ValueKey('${widget.tab}_${items[i].id}'),
            post: items[i],
            heroTag: 'img_${widget.tab}_${items[i].id}',
            index: i,
          );
        },
      ),
    );
  }
}

class PostCard extends StatelessWidget {
  final Post post;
  final String heroTag;
  final int index;
  const PostCard(
      {super.key,
      required this.post,
      required this.heroTag,
      required this.index});

  @override
  Widget build(BuildContext context) {
    final card = Card(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 350),
            pageBuilder: (_, __, ___) =>
                PostPage(post: post, heroTag: heroTag),
            transitionsBuilder: (_, a, __, child) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween<Offset>(
                        begin: const Offset(0, 0.06), end: Offset.zero)
                    .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
                child: child,
              ),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (post.image != null)
              Hero(
                tag: heroTag,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: CachedNetworkImage(
                    imageUrl: post.image!,
                    fit: BoxFit.cover,
                    placeholder: (_, __) =>
                        Container(color: Colors.grey.shade300),
                    errorWidget: (_, __, ___) => Container(
                        color: Colors.grey.shade300,
                        child: const Icon(Icons.image_not_supported)),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(post.title,
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          height: 1.5)),
                  if (post.excerpt.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(post.excerpt,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14, color: Colors.black54, height: 1.6)),
                  ],
                  const SizedBox(height: 8),
                  Text(fmtDate(post.date),
                      style:
                          const TextStyle(fontSize: 12, color: Colors.black45)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return card
        .animate()
        .fadeIn(delay: ((index % 10) * 60).ms, duration: 450.ms)
        .slideY(begin: 0.08, end: 0);
  }
}

class PostPage extends StatelessWidget {
  final Post post;
  final String heroTag;
  const PostPage({super.key, required this.post, required this.heroTag});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kRed,
        foregroundColor: Colors.white,
        title: const Text('فجر السودان'),
      ),
      body: ListView(
        children: [
          if (post.image != null)
            Hero(
              tag: heroTag,
              child: CachedNetworkImage(
                imageUrl: post.image!,
                width: double.infinity,
                fit: BoxFit.cover,
                placeholder: (_, __) =>
                    Container(height: 220, color: Colors.grey.shade300),
                errorWidget: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(post.title,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold, height: 1.5)),
                const SizedBox(height: 8),
                Text(fmtDate(post.date),
                    style: const TextStyle(color: Colors.black45)),
                const Divider(height: 28),
                HtmlWidget(
                  post.content,
                  textStyle: const TextStyle(fontSize: 17, height: 1.9),
                ),
              ],
            ),
          )
              .animate()
              .fadeIn(duration: 500.ms)
              .slideY(begin: 0.05, end: 0),
        ],
      ),
    );
  }
}
