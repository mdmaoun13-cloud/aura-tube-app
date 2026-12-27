import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String kBaseUrl = 'https://auratube.xo.je';
const Color kBrandBlue = Color(0xFF0035FF);

void main() => runApp(const AuraTubeApp());

class AuraTubeApp extends StatelessWidget {
  const AuraTubeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Tube',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(seedColor: kBrandBlue, primary: kBrandBlue),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createStateState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final cats = ['All', 'Entertainment', 'Education', 'Natok / Movie', 'Gaming', 'Personal Bloge'];
  String cat = 'All';
  bool loading = true;
  List videos = [];

  @override
  void initState() {
    super.initState();
    fetchFeed();
  }

  Future<void> fetchFeed() async {
    setState(() => loading = true);
    try {
      final res = await http.get(Uri.parse('$kBaseUrl/api/feed.php?cat=${Uri.encodeComponent(cat)}'));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body);
        videos = (j['videos'] as List?) ?? [];
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: kBrandBlue, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
            const Text('Aura Tube', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.black)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SearchScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: cats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = cats[i];
                final active = c == cat;
                return ChoiceChip(
                  label: Text(c),
                  selected: active,
                  selectedColor: kBrandBlue,
                  labelStyle: TextStyle(color: active ? Colors.white : Colors.black, fontWeight: FontWeight.w700),
                  onSelected: (_) {
                    cat = c;
                    fetchFeed();
                  },
                );
              },
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator(color: kBrandBlue))
                : RefreshIndicator(
                    color: kBrandBlue,
                    onRefresh: fetchFeed,
                    child: ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: videos.length,
                      itemBuilder: (_, i) {
                        final v = videos[i] as Map;
                        final thumb = '${v['thumb_url'] ?? ''}';
                        final imgUrl = thumb.startsWith('http') ? thumb : '$kBaseUrl/$thumb';
                        return InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => WatchScreen(videoId: int.tryParse('${v['id']}') ?? 0)),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: AspectRatio(
                                    aspectRatio: 16 / 9,
                                    child: Image.network(
                                      imgUrl,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(color: Colors.black),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text('${v['title'] ?? ''}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                                Text(
                                  '${v['creator_name'] ?? 'Creator'} • ${v['views'] ?? 0} views',
                                  style: const TextStyle(fontSize: 12.5, color: Color(0xFF4B5563)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  List channels = [];
  List videos = [];

  Future<void> runSearch(String q) async {
    if (q.trim().isEmpty) return;
    final res = await http.get(Uri.parse('$kBaseUrl/api/search.php?q=${Uri.encodeComponent(q.trim())}'));
    if (res.statusCode == 200) {
      final j = jsonDecode(res.body);
      setState(() {
        channels = (j['channels'] as List?) ?? [];
        videos = (j['videos'] as List?) ?? [];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Search ID, @username, video...', border: InputBorder.none),
          onSubmitted: runSearch,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (channels.isNotEmpty) const Text('Channels', style: TextStyle(fontWeight: FontWeight.w800)),
          ...channels.map((c) => ListTile(
                title: Text('${c['full_name'] ?? ''}'),
                subtitle: Text('@${c['username'] ?? ''} • ID #${c['id']}'),
              )),
          if (videos.isNotEmpty) const Text('Videos', style: TextStyle(fontWeight: FontWeight.w800)),
          ...videos.map((v) => ListTile(
                title: Text('${v['title'] ?? ''}'),
                subtitle: Text('${v['views'] ?? 0} views'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => WatchScreen(videoId: int.tryParse('${v['id']}') ?? 0)),
                ),
              )),
        ],
      ),
    );
  }
}

class WatchScreen extends StatefulWidget {
  final int videoId;
  const WatchScreen({super.key, required this.videoId});
  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  Map? data;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final res = await http.get(Uri.parse('$kBaseUrl/api/watch.php?id=${widget.videoId}'));
    if (res.statusCode == 200) setState(() => data = jsonDecode(res.body));
  }

  @override
  Widget build(BuildContext context) {
    final video = data?['video'] as Map?;
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, title: Text('${video?['title'] ?? 'Watch'}')),
      body: video == null
          ? const Center(child: CircularProgressIndicator(color: kBrandBlue))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Text('${video['title'] ?? ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text('@${video['username'] ?? video['creator_name'] ?? 'creator'} • ${video['views'] ?? 0} views • Likes: ${data?['likes'] ?? 0}'),
                const SizedBox(height: 12),
                Text('${video['description'] ?? ''}'),
              ],
            ),
    );
  }
}
