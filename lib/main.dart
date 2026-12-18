import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

void main() => runApp(FajrApp());

class FajrApp extends StatefulWidget {
  @override
  _FajrAppState createState() => _FajrAppState();
}

class _FajrAppState extends State<FajrApp> {
  bool isDark = false;
  String selectedCat = 'home';
  List posts = [];
  List cats = [];

  final int communityId = 15;
  final int courtAdsId = 22;

  @override
  void initState() {
    super.initState();
    loadHome();
  }

  Future<void> loadHome() async {
    var res = await http.get(Uri.parse(
      'https://fajrsudan.com/wp-json/wp/v2/posts?per_page=20&_embed'));
    var data = jsonDecode(res.body);
    setState(() {
      posts = data.where((p) {
        List c = p['categories'];
        return !c.contains(communityId) && !c.contains(courtAdsId);
      }).toList();
    });
  }

  Future<void> loadCommunity() async {
    var r1 = await http.get(Uri.parse(
      'https://fajrsudan.com/wp-json/wp/v2/posts?categories=$communityId&per_page=20&_embed'));
    var r2 = await http.get(Uri.parse(
      'https://fajrsudan.com/wp-json/wp/v2/posts?categories=$courtAdsId&per_page=20&_embed'));
    setState(() {
      posts = [...jsonDecode(r1.body), ...jsonDecode(r2.body)];
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(primaryColor: Color(0xFF0A3D62)),
      darkTheme: ThemeData.dark(),
      home: Scaffold(
        appBar: AppBar(
          title: Text('فجر السودان'),
          actions: [
            IconButton(
              icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
              onPressed: () => setState(() => isDark = !isDark),
            )
          ],
        ),
        body: Column(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              color: Colors.blue.shade50,
              child: Row(
                children: [Icon(Icons.wb_sunny), SizedBox(width: 8),
                  Text('الخرطوم: 32° - مشمس')],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  catChip('home', 'الرئيسية'),
                  catChip('politics', 'سياسة'),
                  catChip('sport', 'رياضة'),
                  catChip('economy', 'اقتصاد'),
                  catChip('community', 'قضايا المجتمع'),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: posts.length,
                itemBuilder: (c, i) {
                  var p = posts[i];
                  var isCourt = (p['categories'] as List).contains(courtAdsId);
                  return Card(
                    child: ListTile(
                      leading: p['_embedded'] != null
                        ? Image.network(p['_embedded']['wp:featuredmedia'][0]['source_url'], width: 80, fit: BoxFit.cover)
                        : null,
                      title: Text(p['title']['rendered'].toString().replaceAll(RegExp(r'<[^>]*>'), '')),
                      subtitle: isCourt ? Text('إعلان محكمة', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)) : null,
                      onTap: () => openArticle(p),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget catChip(String id, String label) {
    bool active = selectedCat == id;
    return Padding(
      padding: EdgeInsets.all(4),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) {
          setState(() => selectedCat = id);
          if (id == 'community') loadCommunity();
          else if (id == 'home') loadHome();
        },
      ),
    );
  }

  void openArticle(p) {}
}
