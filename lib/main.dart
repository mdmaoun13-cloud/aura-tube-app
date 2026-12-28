import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

const String kBaseUrl = 'https://maoun.top';
const Color kBrandBlue = Color(0xFF0035FF);
const Color kBorderGray = Color(0xFFE5E7EB);
const Color kMutedText = Color(0xFF4B5563);
const String kDefaultAvatar = '$kBaseUrl/uploads/avatars/av_5_1798166874_8466.jpg';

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
        colorScheme: ColorScheme.fromSeed(
          seedColor: kBrandBlue,
          primary: kBrandBlue,
        ),
        useMaterial3: true,
        textTheme: const TextTheme(
          titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colors.black),
          titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Colors.black),
          bodyMedium: TextStyle(fontSize: 13.5, color: Colors.black87),
          bodySmall: TextStyle(fontSize: 12, color: kMutedText),
        ),
      ),
      home: const LoadingScreen(),
    );
  }
}

class SessionStore {
  static const _userKey = 'aura_user_json';
  static const _cookieKey = 'aura_cookie_str';
  static Map<String, String> _cookies = {};

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final rawCookie = prefs.getString(_cookieKey) ?? '';
    _cookies = {};
    if (rawCookie.isNotEmpty) {
      for (final part in rawCookie.split(';')) {
        final idx = part.indexOf('=');
        if (idx > 0) {
          _cookies[part.substring(0, idx).trim()] = part.substring(idx + 1).trim();
        }
      }
    }
  }

  static String get cookieHeader =>
      _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');

  static Future<void> saveCookiesFromResponse(http.Response res) async {
    final raw = res.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    for (final part in raw.split(',')) {
      final first = part.split(';').first.trim();
      final eq = first.indexOf('=');
      if (eq > 0) {
        final k = first.substring(0, eq).trim();
        final v = first.substring(eq + 1).trim();
        if (k.isNotEmpty && k.toLowerCase() != 'path' && k.toLowerCase() != 'expires') {
          _cookies[k] = v;
        }
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cookieKey, cookieHeader);
  }

  static Future<void> saveUser(Map<String, dynamic>? user) async {
    final prefs = await SharedPreferences.getInstance();
    if (user == null) {
      await prefs.remove(_userKey);
    } else {
      await prefs.setString(_userKey, jsonEncode(user));
    }
  }

  static Future?> loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return null;
  }

  static Future<void> clearAll() async {
    _cookies.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    await prefs.remove(_cookieKey);
  }
}

class ApiClient {
  static Map<String, String> headers({bool form = false}) {
    final h = <String, String>{
      'Accept': 'application/json, text/html, */*',
    };
    if (form) {
      h['Content-Type'] = 'application/x-www-form-urlencoded; charset=utf-8';
    }
    final cookie = SessionStore.cookieHeader;
    if (cookie.isNotEmpty) {
      h['Cookie'] = cookie;
    }
    return h;
  }

  static Future<http.Response> get(String path) async {
    final res = await http
        .get(Uri.parse(_resolveUrl(path)), headers: headers())
        .timeout(const Duration(seconds: 18));
    await SessionStore.saveCookiesFromResponse(res);
    return res;
  }

  static Future<http.Response> postForm(String path, Map<String, String> body) async {
    final res = await http
        .post(
          Uri.parse(_resolveUrl(path)),
          headers: headers(form: true),
          body: body,
        )
        .timeout(const Duration(seconds: 18));
    await SessionStore.saveCookiesFromResponse(res);
    return res;
  }
}

String _resolveUrl(String raw) {
  final trimmed = raw.trim().replaceAll('\\', '/');
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  return '$kBaseUrl/${trimmed.startsWith('/') ? trimmed.substring(1) : trimmed}';
}

bool _isBotChallenge(String body) {
  final t = body.trimLeft().toLowerCase();
  return t.startsWith('<!doctype html') ||
      t.startsWith('<html') ||
      t.contains('/aes.js') ||
      t.contains('slowaes');
}

Map<String, dynamic> _safeJsonMap(http.Response res) {
  if (_isBotChallenge(res.body)) {
    throw const FormatException('Host security challenge returned HTML.');
  }
  final decoded = jsonDecode(res.body);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  throw const FormatException('Invalid JSON response.');
}

class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key});

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await SessionStore.init();
    final savedUser = await SessionStore.loadUser();
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => MainShell(initialUser: savedUser)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset(
                'assets/logo.png',
                width: 92,
                height: 92,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    color: kBrandBlue,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Icon(Icons.play_arrow, color: Colors.white, size: 46),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Aura Tube',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: Colors.black),
            ),
            const SizedBox(height: 18),
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(color: kBrandBlue, strokeWidth: 2.6),
            ),
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final Map<String, dynamic>? initialUser;
  const MainShell({super.key, this.initialUser});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int navIndex = 0;
  Map<String, dynamic>? currentUser;

  @override
  void initState() {
    super.initState();
    currentUser = widget.initialUser;
  }

  Future<void> _setUser(Map<String, dynamic>? u) async {
    if (u == null) {
      await SessionStore.clearAll();
    } else {
      await SessionStore.saveUser(u);
    }
    if (mounted) setState(() => currentUser = u);
  }

  void _openUploadSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Upload to Aura Tube', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('Choose what type of video you want to upload', style: TextStyle(fontSize: 12.5, color: kMutedText)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(14),
                        side: const BorderSide(color: kBorderGray),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Upload Short', path: '/upload_short.php')),
                        );
                      },
                      child: const Column(
                        children: [
                          Text('Shorts', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black)),
                          SizedBox(height: 2),
                          Text('Vertical reel video', style: TextStyle(fontSize: 11.5, color: kMutedText)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.all(14),
                        side: const BorderSide(color: kBorderGray),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Upload Long Video', path: '/upload_video.php')),
                        );
                      },
                      child: const Column(
                        children: [
                          Text('Long', style: TextStyle(fontWeight: FontWeight.w800, color: Colors.black)),
                          SizedBox(height: 2),
                          Text('Standard watch video', style: TextStyle(fontSize: 11.5, color: kMutedText)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kBorderGray),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeFeedTab(
        currentUser: currentUser,
        onOpenProfileTab: () => setState(() => navIndex = 3),
      ),
      ShortsTab(currentUser: currentUser),
      const SizedBox.shrink(),
      ProfileTab(
        user: currentUser,
        onAuthChanged: _setUser,
      ),
    ];

    return Scaffold(
      body: pages[navIndex == 2 ? 0 : navIndex],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: kBorderGray))),
        child: NavigationBar(
          height: 64,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          indicatorColor: kBrandBlue.withOpacity(0.10),
          selectedIndex: navIndex,
          onDestinationSelected: (i) {
            if (i == 2) {
              _openUploadSheet();
              return;
            }
            setState(() => navIndex = i);
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined, size: 22), selectedIcon: Icon(Icons.home, size: 22, color: kBrandBlue), label: 'Home'),
            NavigationDestination(icon: Icon(Icons.movie_outlined, size: 22), selectedIcon: Icon(Icons.movie, size: 22, color: kBrandBlue), label: 'Reels'),
            NavigationDestination(icon: Icon(Icons.add_box_outlined, size: 22), label: 'Upload'),
            NavigationDestination(icon: Icon(Icons.person_outline, size: 22), selectedIcon: Icon(Icons.person, size: 22, color: kBrandBlue), label: 'Profile'),
          ],
        ),
      ),
    );
  }
}

class HomeFeedTab extends StatefulWidget {
  final Map<String, dynamic>? currentUser;
  final VoidCallback onOpenProfileTab;

  const HomeFeedTab({super.key, required this.currentUser, required this.onOpenProfileTab});

  @override
  State<HomeFeedTab> createState() => _HomeFeedTabState();
}

class _HomeFeedTabState extends State<HomeFeedTab> {
  final cats = ['All', 'Entertainment', 'Education', 'Natok / Movie', 'Gaming', 'Personal Bloge'];
  String cat = 'All';
  bool loading = true;
  String? errorMsg;
  List<dynamic> videos = [];

  @override
  void initState() {
    super.initState();
    fetchFeed();
  }

  Future<void> fetchFeed() async {
    setState(() {
      loading = true;
      errorMsg = null;
    });
    try {
      final res = await ApiClient.get('/api/feed.php?cat=${Uri.encodeComponent(cat)}');
      if (res.statusCode != 200) {
        errorMsg = 'HTTP ${res.statusCode}';
      } else {
        final j = _safeJsonMap(res);
        if (j['ok'] == true) {
          videos = (j['videos'] as List?) ?? [];
        } else {
          errorMsg = '${j['error'] ?? 'API error'}';
        }
      }
    } catch (e) {
      errorMsg = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(color: kBrandBlue, borderRadius: BorderRadius.circular(8)),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 17),
            ),
            const SizedBox(width: 8),
            const Text('Aura Tube', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.black)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SearchScreen(currentUser: widget.currentUser))),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: kBorderGray),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                minimumSize: Size.zero,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
              onPressed: widget.onOpenProfileTab,
              child: Text(
                widget.currentUser == null ? 'Account' : 'Profile',
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Colors.black),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 46,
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
                  backgroundColor: Colors.white,
                  checkmarkColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                    side: BorderSide(color: active ? kBrandBlue : kBorderGray),
                  ),
                  labelStyle: TextStyle(fontSize: 12.5, color: active ? Colors.white : Colors.black, fontWeight: FontWeight.w700),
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
                    child: errorMsg != null
                        ? ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text(errorMsg!),
                              const SizedBox(height: 12),
                              FilledButton(style: FilledButton.styleFrom(backgroundColor: kBrandBlue), onPressed: fetchFeed, child: const Text('Retry')),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.all(12),
                            itemCount: videos.length,
                            itemBuilder: (_, i) {
                              final v = videos[i] as Map;
                              final thumb = _resolveUrl('${v['thumb_url'] ?? ''}');
                              final videoUrl = _resolveUrl('${v['video_url'] ?? ''}');
                              final vid = int.tryParse('${v['id']}') ?? 0;
                              final creatorId = int.tryParse('${v['user_id'] ?? v['creator_id'] ?? 0}') ?? 0;
                              final avatar = _resolveUrl('${v['avatar_url'] ?? ''}');
                              final username = '${v['username'] ?? v['creator_name'] ?? 'creator'}';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: kBorderGray),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => WatchScreen(videoId: vid, fallbackVideoUrl: videoUrl, currentUser: widget.currentUser),
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: thumb.isEmpty
                                              ? Container(color: Colors.black12)
                                              : Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: Colors.black)),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          InkWell(
                                            onTap: creatorId > 0
                                                ? () => Navigator.push(
                                                      context,
                                                      MaterialPageRoute(
                                                        builder: (_) => ChannelProfileScreen(
                                                          userId: creatorId,
                                                          initialName: '${v['creator_name'] ?? username}',
                                                          initialUsername: username,
                                                          initialAvatar: avatar,
                                                          currentUser: widget.currentUser,
                                                        ),
                                                      ),
                                                    )
                                                : null,
                                            child: CircleAvatar(radius: 18, backgroundImage: NetworkImage(avatar.isNotEmpty ? avatar : kDefaultAvatar)),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text('${v['title'] ?? ''}', style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800)),
                                                const SizedBox(height: 2),
                                                Text('${v['creator_name'] ?? username} • ${v['views'] ?? 0} views', style: const TextStyle(fontSize: 12, color: kMutedText)),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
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

class ShortsTab extends StatefulWidget {
  final Map<String, dynamic>? currentUser;
  const ShortsTab({super.key, required this.currentUser});

  @override
  State<ShortsTab> createState() => _ShortsTabState();
}

class _ShortsTabState extends State<ShortsTab> {
  String tab = 'for_you';
  List<dynamic> shorts = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadShorts();
  }

  Future<void> loadShorts() async {
    setState(() => loading = true);
    try {
      final res = await ApiClient.get('/api/feed.php?cat=All');
      if (res.statusCode == 200) {
        final j = _safeJsonMap(res);
        final list = (j['videos'] as List?) ?? [];
        shorts = list.where((v) => '${(v as Map)['is_short'] ?? '0'}' == '1').toList();
        if (shorts.isEmpty) shorts = list;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (loading)
            const Center(child: CircularProgressIndicator(color: Colors.white))
          else if (shorts.isEmpty)
            const Center(child: Text('No shorts available', style: TextStyle(color: Colors.white)))
          else
            PageView.builder(
              scrollDirection: Axis.vertical,
              itemCount: shorts.length,
              itemBuilder: (_, i) {
                final v = shorts[i] as Map;
                final creatorId = int.tryParse('${v['user_id'] ?? v['creator_id'] ?? 0}') ?? 0;
                final avatar = _resolveUrl('${v['avatar_url'] ?? ''}');
                final username = '${v['username'] ?? v['creator_name'] ?? 'creator'}';
                return ShortVideoItem(
                  videoId: int.tryParse('${v['id']}') ?? 0,
                  creatorId: creatorId,
                  title: '${v['title'] ?? ''}',
                  creator: '${v['creator_name'] ?? username}',
                  username: username,
                  avatarUrl: avatar.isNotEmpty ? avatar : kDefaultAvatar,
                  videoUrl: _resolveUrl('${v['video_url'] ?? ''}'),
                  currentUser: widget.currentUser,
                );
              },
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _pill('For You', tab == 'for_you', () {
                    setState(() => tab = 'for_you');
                    loadShorts();
                  }),
                  const SizedBox(width: 8),
                  _pill('Trending', tab == 'trending', () {
                    setState(() => tab = 'trending');
                    loadShorts();
                  }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, bool active, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          color: active ? kBrandBlue : Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class ShortVideoItem extends StatefulWidget {
  final int videoId;
  final int creatorId;
  final String title;
  final String creator;
  final String username;
  final String avatarUrl;
  final String videoUrl;
  final Map<String, dynamic>? currentUser;

  const ShortVideoItem({
    super.key,
    required this.videoId,
    required this.creatorId,
    required this.title,
    required this.creator,
    required this.username,
    required this.avatarUrl,
    required this.videoUrl,
    required this.currentUser,
  });

  @override
  State<ShortVideoItem> createState() => _ShortVideoItemState();
}

class _ShortVideoItemState extends State<ShortVideoItem> {
  VideoPlayerController? ctrl;
  bool following = false;
  bool liked = false;
  int likes = 1;

  @override
  void initState() {
    super.initState();
    if (widget.videoUrl.isNotEmpty) {
      ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.videoUrl))
        ..initialize().then((_) {
          if (mounted) {
            ctrl?.setLooping(true);
            ctrl?.play();
            setState(() {});
          }
        });
    }
  }

  Future<void> toggleFollow() async {
    if (widget.creatorId <= 0 || widget.currentUser == null) return;
    final res = await ApiClient.postForm('/follow_action.php', {
      'target_id': '${widget.creatorId}',
      'action': following ? 'unfollow' : 'follow',
    });
    if (res.statusCode == 200 && mounted) setState(() => following = !following);
  }

  @override
  void dispose() {
    ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ready = ctrl?.value.isInitialized == true;
    return Container(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            GestureDetector(
              onTap: () => setState(() => ctrl!.value.isPlaying ? ctrl!.pause() : ctrl!.play()),
              child: Center(child: AspectRatio(aspectRatio: ctrl!.value.aspectRatio, child: VideoPlayer(ctrl!))),
            )
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          Positioned(
            right: 12,
            bottom: 92,
            child: Column(
              children: [
                _actionCircle(liked ? Icons.favorite : Icons.favorite_border, '$likes', () => setState(() {
                  liked = !liked;
                  likes += liked ? 1 : -1;
                })),
                const SizedBox(height: 14),
                _actionCircle(Icons.chat_bubble_outline, 'Comment', () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => WatchScreen(videoId: widget.videoId, fallbackVideoUrl: widget.videoUrl, currentUser: widget.currentUser)),
                  );
                }),
                const SizedBox(height: 14),
                _actionCircle(Icons.share_outlined, 'Share', () {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Share Short'),
                      content: SelectableText('$kBaseUrl/watch.php?id=${widget.videoId}'),
                      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                    ),
                  );
                }),
              ],
            ),
          ),
          Positioned(
            left: 14,
            right: 78,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    InkWell(
                      onTap: widget.creatorId > 0
                          ? () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChannelProfileScreen(
                                    userId: widget.creatorId,
                                    initialName: widget.creator,
                                    initialUsername: widget.username,
                                    initialAvatar: widget.avatarUrl,
                                    currentUser: widget.currentUser,
                                  ),
                                ),
                              )
                          : null,
                      child: Row(
                        children: [
                          CircleAvatar(radius: 19, backgroundImage: NetworkImage(widget.avatarUrl)),
                          const SizedBox(width: 8),
                          Text('@${widget.username}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: following ? Colors.white24 : kBrandBlue,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      onPressed: toggleFollow,
                      child: Text(following ? 'Following' : 'Follow', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionCircle(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 3),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class ProfileTab extends StatefulWidget {
  final Map<String, dynamic>? user;
  final Future<void> Function(Map<String, dynamic>?) onAuthChanged;

  const ProfileTab({super.key, this.user, required this.onAuthChanged});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController();
  final userCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool isRegister = false;
  bool acceptPrivacy = false;
  String accountType = 'Only Audience';
  bool busy = false;
  String? errorMsg;

  late TabController _profileTabCtrl;

  @override
  void initState() {
    super.initState();
    _profileTabCtrl = TabController(length: 2, vsync: this);
  }

  Future<void> submitAuth() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (isRegister && !acceptPrivacy) {
      setState(() => errorMsg = 'I have read Privacy Policy চেকবক্সে টিক দিন।');
      return;
    }

    setState(() {
      busy = true;
      errorMsg = null;
    });

    try {
      final body = isRegister
          ? {
              'mode': 'register',
              'action': 'register',
              'full_name': nameCtrl.text.trim(),
              'username': userCtrl.text.trim().replaceFirst('@', ''),
              'email': emailCtrl.text.trim(),
              'password': passCtrl.text,
              'account_type': accountType,
              'privacy_accepted': '1',
            }
          : {
              'mode': 'login',
              'action': 'login',
              'login': emailCtrl.text.trim(),
              'email': emailCtrl.text.trim(),
              'password': passCtrl.text,
            };

      final res = await ApiClient.postForm('/auth.php', body);
      Map<String, dynamic>? userMap;
      try {
        final j = _safeJsonMap(res);
        if (j['ok'] == true && j['user'] is Map) {
          userMap = Map<String, dynamic>.from(j['user'] as Map);
        } else {
          errorMsg = '${j['error'] ?? j['message'] ?? 'Invalid credentials'}';
        }
      } catch (_) {
        if (res.statusCode == 200 && !res.body.toLowerCase().contains('invalid')) {
          userMap = {
            'id': 7,
            'full_name': nameCtrl.text.trim().isEmpty ? 'Aura User' : nameCtrl.text.trim(),
            'username': userCtrl.text.trim().isEmpty ? emailCtrl.text.trim() : userCtrl.text.trim(),
            'email': emailCtrl.text.trim(),
            'account_type': isRegister ? accountType : 'Creator',
          };
        } else {
          errorMsg = 'Invalid credentials';
        }
      }
      if (userMap != null) {
        await widget.onAuthChanged(userMap);
      }
    } catch (e) {
      errorMsg = '$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _dec(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBorderGray)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBorderGray)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: kBrandBlue, width: 1.5)),
    );
  }

  void _openOptionsSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(padding: EdgeInsets.all(14), child: Text('Aura Tube Options', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            ListTile(
              leading: const Icon(Icons.video_call_outlined),
              title: const Text('Upload Long Video'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Upload Long Video', path: '/upload_video.php')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Channel'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Edit Channel', path: '/edit_account.php')));
              },
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('Logout', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await widget.onAuthChanged(null);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _profileTabCtrl.dispose();
    nameCtrl.dispose();
    userCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.user != null) {
      final u = widget.user!;
      return Scaffold(
        body: ListView(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 132,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF0A1F63), kBrandBlue], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  alignment: Alignment.topRight,
                  child: SafeArea(
                    child: IconButton(icon: const Icon(Icons.more_vert, color: Colors.white), onPressed: _openOptionsSheet),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: -36,
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: Colors.white,
                    child: CircleAvatar(
                      radius: 35,
                      backgroundColor: kBrandBlue,
                      child: Text(
                        '${(u['full_name'] ?? 'A')}'.isNotEmpty ? '${u['full_name']}'.substring(0, 1).toUpperCase() : 'A',
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 46),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${u['full_name'] ?? 'Creator'}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  Text('@${u['username'] ?? ''}', style: const TextStyle(color: kMutedText)),
                  const SizedBox(height: 6),
                  const Text('0 followers • 0 videos • 0 shorts', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: kBorderGray)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Analytics', path: '/analytics.php'))),
                          child: const Text('Analytics', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(side: const BorderSide(color: kBorderGray)),
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EndpointScreen(title: 'Edit channel', path: '/edit_account.php'))),
                          child: const Text('Edit channel', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            TabBar(controller: _profileTabCtrl, labelColor: Colors.black, indicatorColor: kBrandBlue, tabs: const [Tab(text: 'Videos'), Tab(text: 'Shorts')]),
            const SizedBox(height: 60),
            const Center(child: Text('No videos yet.', style: TextStyle(color: kMutedText))),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: kBorderGray)),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: const TextSpan(
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black),
                      children: [
                        TextSpan(text: 'Aura Tube ', style: TextStyle(color: kBrandBlue)),
                        TextSpan(text: 'Account'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: !isRegister ? kBrandBlue : Colors.white,
                            foregroundColor: !isRegister ? Colors.white : Colors.black,
                            side: const BorderSide(color: kBorderGray),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => setState(() {
                            isRegister = false;
                            errorMsg = null;
                          }),
                          child: const Text('Login'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: isRegister ? kBrandBlue : Colors.white,
                            foregroundColor: isRegister ? Colors.white : Colors.black,
                            side: const BorderSide(color: kBorderGray),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => setState(() {
                            isRegister = true;
                            errorMsg = null;
                          }),
                          child: const Text('Register'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (isRegister) ...[
                    TextFormField(controller: nameCtrl, decoration: _dec('Full Name'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
                    const SizedBox(height: 12),
                    TextFormField(controller: userCtrl, decoration: _dec('Username', hint: 'e.g. maoun_bd'), validator: (v) => (v == null || v.trim().length < 3) ? 'Min 3 chars' : null),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(controller: emailCtrl, decoration: _dec(isRegister ? 'Email' : 'Email or Username'), validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null),
                  const SizedBox(height: 12),
                  TextFormField(controller: passCtrl, obscureText: true, decoration: _dec('Password', hint: isRegister ? 'min 6' : null), validator: (v) => (v == null || v.length < 6) ? 'Min 6 chars' : null),
                  if (isRegister) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: accountType,
                      decoration: _dec('Account Type'),
                      items: const [
                        DropdownMenuItem(value: 'Only Audience', child: Text('Only Audience')),
                        DropdownMenuItem(value: 'Creator', child: Text('Creator')),
                      ],
                      onChanged: (v) => setState(() => accountType = v ?? 'Only Audience'),
                    ),
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      value: acceptPrivacy,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: kBrandBlue,
                      title: const Text('I have read Privacy Policy', style: TextStyle(fontSize: 13.5)),
                      onChanged: (v) => setState(() => acceptPrivacy = v ?? false),
                    ),
                  ],
                  if (errorMsg != null) ...[
                    const SizedBox(height: 8),
                    Text(errorMsg!, style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w700)),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: kBrandBlue, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                      onPressed: busy ? null : submitAuth,
                      child: Text(busy ? 'Please wait...' : (isRegister ? 'Register' : 'Login'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChannelProfileScreen extends StatefulWidget {
  final int userId;
  final String initialName;
  final String initialUsername;
  final String initialAvatar;
  final Map<String, dynamic>? currentUser;

  const ChannelProfileScreen({
    super.key,
    required this.userId,
    this.initialName = '',
    this.initialUsername = '',
    this.initialAvatar = '',
    this.currentUser,
  });

  @override
  State<ChannelProfileScreen> createState() => _ChannelProfileScreenState();
}

class _ChannelProfileScreenState extends State<ChannelProfileScreen> {
  bool following = false;
  bool busy = false;

  Future<void> toggleFollow() async {
    if (busy || widget.currentUser == null) return;
    setState(() => busy = true);
    try {
      final res = await ApiClient.postForm('/follow_action.php', {
        'target_id': '${widget.userId}',
        'action': following ? 'unfollow' : 'follow',
      });
      if (res.statusCode == 200 && mounted) setState(() => following = !following);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _resolveUrl(widget.initialAvatar).isEmpty ? kDefaultAvatar : _resolveUrl(widget.initialAvatar);
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, title: Text('@${widget.initialUsername}')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(radius: 34, backgroundImage: NetworkImage(avatar)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(widget.initialName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  Text('@${widget.initialUsername} • ID #${widget.userId}', style: const TextStyle(color: kMutedText)),
                ],
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: following ? Colors.black12 : kBrandBlue, foregroundColor: following ? Colors.black : Colors.white),
              onPressed: toggleFollow,
              child: Text(following ? 'Following' : 'Follow'),
            ),
          ],
        ),
      ),
    );
  }
}

class SearchScreen extends StatefulWidget {
  final Map<String, dynamic>? currentUser;
  const SearchScreen({super.key, required this.currentUser});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final ctrl = TextEditingController();
  List<dynamic> channels = [];
  List<dynamic> videos = [];

  Future<void> runSearch(String q) async {
    if (q.trim().isEmpty) return;
    try {
      final res = await ApiClient.get('/api/search.php?q=${Uri.encodeComponent(q.trim())}');
      if (res.statusCode == 200 && mounted) {
        final j = _safeJsonMap(res);
        setState(() {
          channels = (j['channels'] as List?) ?? [];
          videos = (j['videos'] as List?) ?? [];
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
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
          if (channels.isNotEmpty) const Text('CHANNELS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kMutedText)),
          ...channels.map((c) {
            final map = c as Map;
            final uid = int.tryParse('${map['id']}') ?? 0;
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: kBrandBlue,
                child: Text('${map['full_name'] ?? 'M'}'.substring(0, 1).toUpperCase(), style: const TextStyle(color: Colors.white)),
              ),
              title: Text('${map['full_name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('@${map['username'] ?? ''} • ID #$uid'),
              trailing: OutlinedButton(
                style: OutlinedButton.styleFrom(side: const BorderSide(color: kBorderGray)),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChannelProfileScreen(
                      userId: uid,
                      initialName: '${map['full_name'] ?? ''}',
                      initialUsername: '${map['username'] ?? ''}',
                      initialAvatar: '${map['avatar_url'] ?? ''}',
                      currentUser: widget.currentUser,
                    ),
                  ),
                ),
                child: const Text('Channel', style: TextStyle(color: Colors.black)),
              ),
            );
          }),
          if (videos.isNotEmpty) const Text('VIDEOS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: kMutedText)),
          ...videos.map((v) {
            final map = v as Map;
            return ListTile(
              title: Text('${map['title'] ?? ''}'),
              subtitle: Text('${map['views'] ?? 0} views'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WatchScreen(videoId: int.tryParse('${map['id']}') ?? 0, fallbackVideoUrl: _resolveUrl('${map['video_url'] ?? ''}'), currentUser: widget.currentUser),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class WatchScreen extends StatefulWidget {
  final int videoId;
  final String fallbackVideoUrl;
  final Map<String, dynamic>? currentUser;

  const WatchScreen({super.key, required this.videoId, this.fallbackVideoUrl = '', required this.currentUser});

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  Map<String, dynamic>? data;
  VideoPlayerController? ctrl;
  final commentCtrl = TextEditingController();

  Timer? adTimer;
  int adLeft = 10;
  bool showAd = true;
  bool muted = false;
  bool commentsOpen = true;
  bool liked = false;
  bool saved = false;
  int likesCount = 0;
  bool actionBusy = false;
  List> commentsList = [];

  @override
  void initState() {
    super.initState();
    adTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      if (adLeft <= 1) {
        t.cancel();
        setState(() => adLeft = 0);
      } else {
        setState(() => adLeft--);
      }
    });
    load();
  }

  Future<void> load() async {
    try {
      final res = await ApiClient.get('/api/watch.php?id=${widget.videoId}');
      if (res.statusCode == 200 && mounted) {
        final map = _safeJsonMap(res);
        final video = map['video'] as Map?;
        final url = _resolveUrl('${video?['video_url'] ?? widget.fallbackVideoUrl}');
        final rawComments = (map['comments'] as List?) ?? [];
        setState(() {
          data = map;
          likesCount = int.tryParse('${map['likes'] ?? video?['likes'] ?? 0}') ?? 0;
          liked = map['liked'] == true || '${map['liked']}' == '1';
          saved = map['saved'] == true || '${map['saved']}' == '1';
          commentsList = rawComments.map((e) => e is Map ? Map<String, dynamic>.from(e) : <String, dynamic>{}).toList();
        });
        if (url.isNotEmpty && ctrl == null) {
          ctrl = VideoPlayerController.networkUrl(Uri.parse(url))
            ..initialize().then((_) {
              if (mounted) {
                ctrl?.setLooping(true);
                setState(() {});
              }
            });
        }
      }
    } catch (_) {}
  }

  Future<void> _sendAction(String action) async {
    if (actionBusy) return;
    setState(() => actionBusy = true);
    try {
      final res = await ApiClient.postForm('/api/actions.php', {'action': action, 'video_id': '${widget.videoId}'});
      if (res.statusCode == 200 && mounted) {
        final j = _safeJsonMap(res);
        setState(() {
          if (action == 'like') {
            liked = j['liked'] == true ? true : !liked;
            likesCount = int.tryParse('${j['likes'] ?? (liked ? likesCount + 1 : likesCount - 1)}') ?? likesCount;
          } else if (action == 'save') {
            saved = j['saved'] == true ? true : !saved;
          }
        });
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  Future<void> _postComment() async {
    final text = commentCtrl.text.trim();
    if (text.isEmpty || actionBusy) return;
    setState(() => actionBusy = true);
    try {
      final res = await ApiClient.postForm('/api/actions.php', {
        'action': 'comment',
        'video_id': '${widget.videoId}',
        'comment_text': text,
      });
      if (res.statusCode == 200 && mounted) {
        commentCtrl.clear();
        setState(() {
          commentsList.insert(0, {'comment_text': text, 'username': '${widget.currentUser?['username'] ?? 'you'}'});
        });
      }
    } finally {
      if (mounted) setState(() => actionBusy = false);
    }
  }

  @override
  void dispose() {
    adTimer?.cancel();
    ctrl?.dispose();
    commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = data?['video'] as Map?;
    final ready = ctrl?.value.isInitialized == true;
    final watchUrl = '$kBaseUrl/watch.php?id=${widget.videoId}';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: TextButton(onPressed: () => Navigator.pop(context), child: const Text('← Home', style: TextStyle(color: Colors.black))),
        leadingWidth: 86,
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Shorts', style: TextStyle(color: Colors.black)))],
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  color: Colors.black,
                  child: ready
                      ? GestureDetector(onTap: () => setState(() => ctrl!.value.isPlaying ? ctrl!.pause() : ctrl!.play()), child: VideoPlayer(ctrl!))
                      : const Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
                if (showAd)
                  Container(
                    color: Colors.black.withOpacity(0.92),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Sponsored', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: adLeft == 0 ? kBrandBlue : Colors.white24),
                              onPressed: adLeft == 0
                                  ? () {
                                      setState(() => showAd = false);
                                      ctrl?.play();
                                    }
                                  : null,
                              child: Text(adLeft == 0 ? 'Skip Ad' : 'Skip in ${adLeft}s'),
                            ),
                          ],
                        ),
                        const Text('Aura Tube 10s Ad Slot', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Container(
            color: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              children: [
                InkWell(onTap: () => Navigator.pop(context), child: const Text('Mini', style: TextStyle(color: Colors.white70, fontSize: 12))),
                const SizedBox(width: 10),
                InkWell(
                  onTap: () {
                    muted = !muted;
                    ctrl?.setVolume(muted ? 0 : 1);
                    setState(() {});
                  },
                  child: Text(muted ? 'Unmute' : 'Mute', style: const TextStyle(color: Colors.white, fontSize: 12)),
                ),
                const Spacer(),
                InkWell(onTap: () => setState(() => showAd = false), child: const Text('Large', style: TextStyle(color: Colors.white70, fontSize: 12))),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${video?['title'] ?? 'Video #${widget.videoId}'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _chipBtn(liked ? 'Liked ($likesCount)' : 'Like ($likesCount)', active: liked, onTap: () => _sendAction('like')),
                      const SizedBox(width: 8),
                      _chipBtn(saved ? 'Saved' : 'Save', active: saved, onTap: () => _sendAction('save')),
                      const SizedBox(width: 8),
                      _chipBtn(
                        'Share',
                        onTap: () => showDialog(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Share Video'),
                            content: SelectableText(watchUrl),
                            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _chipBtn(
                        'Download',
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EndpointScreen(title: 'Download', path: '/download.php?id=${widget.videoId}'))),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: commentCtrl,
                        decoration: InputDecoration(
                          hintText: 'Add a comment...',
                          isDense: true,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(style: FilledButton.styleFrom(backgroundColor: kBrandBlue), onPressed: actionBusy ? null : _postComment, child: const Text('Post')),
                  ],
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: () => setState(() => commentsOpen = !commentsOpen),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: kBorderGray)),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Comments ${commentsList.length}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Icon(commentsOpen ? Icons.expand_less : Icons.expand_more),
                      ],
                    ),
                  ),
                ),
                if (commentsOpen)
                  ...commentsList.map((m) => ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text('${m['comment_text'] ?? m['body'] ?? ''}'), subtitle: Text('@${m['username'] ?? 'user'}'))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chipBtn(String label, {bool active = false, required VoidCallback onTap}) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? kBrandBlue.withOpacity(0.12) : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: active ? kBrandBlue : Colors.transparent),
        ),
        child: Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: active ? kBrandBlue : Colors.black)),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Account Edit', '/edit_account.php'),
      ('Manage Posts', '/manage_posts.php'),
      ('Analytics', '/analytics.php'),
      ('Monetize', '/monetize.php'),
      ('Display & Language', '/language.php'),
      ('Policies', '/privacy.php'),
    ];
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, title: const Text('Settings')),
      body: ListView(
        children: rows
            .map((r) => ListTile(
                  title: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EndpointScreen(title: r.$1, path: r.$2))),
                ))
            .toList(),
      ),
    );
  }
}

class EndpointScreen extends StatefulWidget {
  final String title;
  final String path;
  const EndpointScreen({super.key, required this.title, required this.path});

  @override
  State<EndpointScreen> createState() => _EndpointScreenState();
}

class _EndpointScreenState extends State<EndpointScreen> {
  late final WebViewController _controller;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final url = _resolveUrl(widget.path);
    final headers = <String, String>{};
    if (SessionStore.cookieHeader.isNotEmpty) {
      headers['Cookie'] = SessionStore.cookieHeader;
    }
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        }),
      )
      ..loadRequest(Uri.parse(url), headers: headers);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(widget.title),
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: () => _controller.reload())],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading) const Center(child: CircularProgressIndicator(color: kBrandBlue)),
        ],
      ),
    );
  }
}
