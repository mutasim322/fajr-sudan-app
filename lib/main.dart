import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const FajrApp());
}

class FajrApp extends StatelessWidget {
  const FajrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'فجر السودان',
      locale: const Locale('ar'),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        );
      },
      theme: ThemeData(
        primaryColor: const Color(0xFF0D47A1),
        scaffoldBackgroundColor: Colors.white,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<dynamic> news = [];
  bool loading = true;
  String error = '';
  String selectedCategory = 'الرئيسية';

  final List<String> categories = [
    'الرئيسية',
    'سياسة',
    'اقتصاد',
    'رياضة',
    'ثقافة',
    'مجتمع',
    'تقنية',
    'صحة',
    'عالم',
    'آراء',
    'حوادث',
    'منوعات',
  ];

  @override
  void initState() {
    super.initState();
    fetchNews();
  }

  Future<void> fetchNews() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final url = Uri.parse(
          'https://fajrsudan.net/wp-json/wp/v2/posts?_embed&per_page=20');
      final res = await http.get(url).timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        setState(() {
          news = json.decode(res.body);
          loading = false;
        });
      } else {
        setState(() {
          error = 'تعذر تحميل الاخبار';
          loading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = 'تحقق من الاتصال بالانترنت وحاول مجددا';
        loading = false;
      });
    }
  }

  String cleanText(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .trim();
  }

  String getImage(dynamic item) {
    try {
      return item['_embedded']['wp:featuredmedia']
