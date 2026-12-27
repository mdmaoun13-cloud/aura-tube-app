import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

const String kBaseUrl = 'https://maoun.top';
const Color kBrandBlue = Color(0xFF0035FF);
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
      ),
      home: const MainShell(),
    );
  }
}

class ApiClient {
  static final Map<String, String> _cookies = {};

  static Map<String, String> headers({bool form = false}) {
    final h = <String, String>{
      'Accept': 'application/json, text/html, */*',
    };
    if (form) {
      h['Content-Type'] = 'application/x-www-form-urlencoded; charset=utf-8';
    }
    if (_cookies.isNotEmpty) {
      h['Cookie'] = _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    }
    return h;
  }

  static void _saveCookies(http.Response res) {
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
  }

  static Future<http.Response> get(String path) async {
    final res = await http
        .get(Uri.parse(_resolveUrl(path)), headers: headers())
        .timeout(const Duration(seconds: 18));
    _saveCookies(res);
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
    _saveCookies(res);
    return res;
  }

  static void clearSession() => _cookies.clear();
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

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int navIndex = 0;
  Map<String, dynamic>? currentUser;

  void _openUploadSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Upload & Studio',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.video_call, color: kBrandBlue),
                title: const Text('Upload Long Video'),
                subtitle: const Text('upload_video.php'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WebFeatureScreen(
                        title: 'Upload Video',
                        path: '/upload_video.php',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.movie_creation_outlined, color: kBrandBlue),
                title: const Text('Upload Short'),
                subtitle: const Text('upload_short.php'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WebFeatureScreen(
                        title: 'Upload Short',
                        path: '/upload_short.php',
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.cloud_upload_outlined, color: kBrandBlue),
                title: const Text('Upload Center'),
                subtitle: const Text('upload.php'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const WebFeatureScreen(
                        title: 'Upload',
                        path: '/upload.php',
                      ),
                    ),
                  );
                },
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
        onAuthChanged: (u) {
          if (u == null) ApiClient.clearSession();
          setState(() => currentUser = u);
        },
      ),
    ];

    return Scaffold(
      body: pages[navIndex == 2 ? 0 : navIndex],
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: kBrandBlue.withOpacity(0.12),
        selectedIndex: navIndex,
        onDestinationSelected: (i) {
          if (i == 2) {
            _openUploadSheet();
            return;
          }
          setState(() => navIndex = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home, color: kBrandBlue),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline),
            selectedIcon: Icon(Icons.play_circle, color: kBrandBlue),
            label: 'Shorts',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            label: 'Upload',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person, color: kBrandBlue),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

class HomeFeedTab extends StatefulWidget {
  final Map<String, dynamic>? currentUser;
  final VoidCallback onOpenProfileTab;

  const HomeFeedTab({
    super.key,
    required this.currentUser,
    required this.onOpenProfileTab,
  });

  @override
  State<HomeFeedTab> createState() => _HomeFeedTabState();
}

class _HomeFeedTabState extends State<HomeFeedTab> {
  final cats = [
    'All',
    'Entertainment',
    'Education',
    'Natok / Movie',
    'Gaming',
    'Personal Bloge',
  ];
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
      final res = await ApiClient.get(
        '/api/feed.php?cat=${Uri.encodeComponent(cat)}',
      );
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
        title: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: kBrandBlue,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.play_arrow, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 8),
            const Text(
              'Aura Tube',
              style: TextStyle(fontWeight: FontWeight.w900, color: Colors.black),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SearchScreen(currentUser: widget.currentUser),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.grid_view_rounded, color: Colors.black),
            onPressed: () => showStudioMenu(context),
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
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    color: active ? Colors.white : Colors.black,
                    fontWeight: FontWeight.w700,
                  ),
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
                              FilledButton(
                                style: FilledButton.styleFrom(backgroundColor: kBrandBlue),
                                onPressed: fetchFeed,
                                child: const Text('Retry'),
                              ),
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

                              return Padding(
                                padding: const EdgeInsets.only(bottom: 18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InkWell(
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => WatchScreen(
                                            videoId: vid,
                                            fallbackVideoUrl: videoUrl,
                                            currentUser: widget.currentUser,
                                          ),
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: AspectRatio(
                                          aspectRatio: 16 / 9,
                                          child: thumb.isEmpty
                                              ? Container(color: Colors.black12)
                                              : Image.network(
                                                  thumb,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Container(color: Colors.black),
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        InkWell(
                                          borderRadius: BorderRadius.circular(20),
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
                                          child: CircleAvatar(
                                            radius: 19,
                                            backgroundImage: NetworkImage(
                                              avatar.isNotEmpty ? avatar : kDefaultAvatar,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${v['title'] ?? ''}',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              Text(
                                                '@$username • ${v['views'] ?? 0} views',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: Color(0xFF4B5563),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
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
  List<dynamic> shorts = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadShorts();
  }

  Future<void> loadShorts() async {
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
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: kBrandBlue));
    }
    if (shorts.isEmpty) {
      return const Center(child: Text('No shorts available'));
    }
    return PageView.builder(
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
  bool followBusy = false;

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
    if (widget.creatorId <= 0 || followBusy) return;
    if (widget.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ফলো করতে আগে Profile ট্যাব থেকে Login করুন।')),
      );
      return;
    }
    setState(() => followBusy = true);
    try {
      final res = await ApiClient.postForm('/follow_action.php', {
        'target_id': '${widget.creatorId}',
        'action': following ? 'unfollow' : 'follow',
      });
      if (res.statusCode == 200) {
        setState(() => following = !following);
      }
    } finally {
      if (mounted) setState(() => followBusy = false);
    }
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
              child: Center(
                child: AspectRatio(
                  aspectRatio: ctrl!.value.aspectRatio,
                  child: VideoPlayer(ctrl!),
                ),
              ),
            )
          else
            const Center(child: CircularProgressIndicator(color: Colors.white)),
          Positioned(
            left: 16,
            right: 16,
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
                          CircleAvatar(
                            radius: 20,
                            backgroundImage: NetworkImage(widget.avatarUrl),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '@${widget.username}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: following ? Colors.white24 : kBrandBlue,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        minimumSize: Size.zero,
                      ),
                      onPressed: followBusy ? null : toggleFollow,
                      child: Text(following ? 'Following' : 'Follow'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class ProfileTab extends StatefulWidget {
  final Map<String, dynamic>? user;
  final void Function(Map<String, dynamic>?) onAuthChanged;

  const ProfileTab({super.key, this.user, required this.onAuthChanged});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _formKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController();
  final userCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool isRegister = false;
  bool obscure = true;
  bool acceptPrivacy = false;
  String accountType = 'Only Audience';
  bool busy = false;
  String? errorMsg;

  Future<void> submitAuth() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    if (isRegister && !acceptPrivacy) {
      setState(() => errorMsg = 'Privacy Policy চেকবক্সে টিক দিন।');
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
          errorMsg = '${j['error'] ?? j['message'] ?? 'Authentication failed'}';
        }
      } catch (_) {
        if (res.statusCode == 200 && !res.body.toLowerCase().contains('invalid')) {
          userMap = {
            'full_name': nameCtrl.text.trim().isEmpty ? 'Aura User' : nameCtrl.text.trim(),
            'username': userCtrl.text.trim().isEmpty ? emailCtrl.text.trim() : userCtrl.text.trim(),
            'email': emailCtrl.text.trim(),
          };
        } else {
          errorMsg = 'Invalid credentials';
        }
      }

      if (userMap != null) {
        widget.onAuthChanged(userMap);
      }
    } catch (e) {
      errorMsg = '$e';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  InputDecoration _dec(String label, IconData icon, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20, color: const Color(0xFF4B5563)),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kBrandBlue, width: 1.6),
      ),
    );
  }

  @override
  void dispose() {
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
      final uid = int.tryParse('${u['id'] ?? 0}') ?? 0;
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text('Aura Tube Account', style: TextStyle(fontWeight: FontWeight.w900)),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: () => showStudioMenu(context),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundImage: NetworkImage(
                    _resolveUrl('${u['avatar_url'] ?? ''}').isEmpty
                        ? kDefaultAvatar
                        : _resolveUrl('${u['avatar_url'] ?? ''}'),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${u['full_name'] ?? 'Creator'}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                      ),
                      Text('@${u['username'] ?? ''} • ID #$uid'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (uid > 0)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: kBrandBlue),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChannelProfileScreen(
                      userId: uid,
                      initialName: '${u['full_name'] ?? ''}',
                      initialUsername: '${u['username'] ?? ''}',
                      initialAvatar: '${u['avatar_url'] ?? ''}',
                      currentUser: widget.user,
                    ),
                  ),
                ),
                child: const Text('Open Full Channel Profile'),
              ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WebFeatureScreen(
                    title: 'Edit Account',
                    path: '/edit_account.php',
                  ),
                ),
              ),
              child: const Text('Edit Account'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => widget.onAuthChanged(null),
              child: const Text('Logout'),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Aura Tube Account',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: !isRegister ? kBrandBlue : Colors.white,
                            foregroundColor: !isRegister ? Colors.white : Colors.black,
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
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
                            side: const BorderSide(color: Color(0xFFD1D5DB)),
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
                    TextFormField(
                      controller: nameCtrl,
                      decoration: _dec('Full Name', Icons.person_outline),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: userCtrl,
                      decoration: _dec('Username', Icons.alternate_email, hint: 'e.g. maoun_bd'),
                      validator: (v) => (v == null || v.trim().length < 3) ? 'Min 3 chars' : null,
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: emailCtrl,
                    decoration: _dec(
                      isRegister ? 'Email' : 'Email or Username',
                      Icons.mail_outline,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passCtrl,
                    obscureText: obscure,
                    decoration: _dec(
                      'Password',
                      Icons.lock_outline,
                      hint: isRegister ? 'min 6' : null,
                      suffix: IconButton(
                        icon: Icon(obscure ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => obscure = !obscure),
                      ),
                    ),
                    validator: (v) => (v == null || v.length < 6) ? 'Min 6 chars' : null,
                  ),
                  if (isRegister) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: accountType,
                      decoration: _dec('Account Type', Icons.groups_outlined),
                      items: const [
                        DropdownMenuItem(value: 'Only Audience', child: Text('Only Audience')),
                        DropdownMenuItem(value: 'Creator', child: Text('Creator')),
                      ],
                      onChanged: (v) => setState(() => accountType = v ?? 'Only Audience'),
                    ),
                    const SizedBox(height: 10),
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
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        errorMsg!,
                        style: const TextStyle(color: Color(0xFFB91C1C), fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: kBrandBlue),
                      onPressed: busy ? null : submitAuth,
                      child: Text(
                        busy
                            ? 'Please wait...'
                            : (isRegister ? 'Register' : 'Login'),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                      ),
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
  List<dynamic> userVideos = [];

  @override
  void initState() {
    super.initState();
    loadChannelVideos();
  }

  Future<void> loadChannelVideos() async {
    try {
      final res = await ApiClient.get('/api/feed.php?cat=All');
      if (res.statusCode == 200 && mounted) {
        final j = _safeJsonMap(res);
        final list = (j['videos'] as List?) ?? [];
        setState(() {
          userVideos = list.where((v) {
            final m = v as Map;
            final id = int.tryParse('${m['user_id'] ?? m['creator_id'] ?? 0}') ?? 0;
            return id == widget.userId;
          }).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> toggleFollow() async {
    if (busy) return;
    if (widget.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ফলো করতে আগে Login করুন।')),
      );
      return;
    }
    setState(() => busy = true);
    try {
      final res = await ApiClient.postForm('/follow_action.php', {
        'target_id': '${widget.userId}',
        'action': following ? 'unfollow' : 'follow',
      });
      if (res.statusCode == 200) {
        setState(() => following = !following);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final avatar = _resolveUrl(widget.initialAvatar).isEmpty
        ? kDefaultAvatar
        : _resolveUrl(widget.initialAvatar);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(widget.initialUsername.isEmpty ? 'Channel #${widget.userId}' : '@${widget.initialUsername}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WebFeatureScreen(
                  title: 'Web Profile',
                  path: '/profile.php?id=${widget.userId}',
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              CircleAvatar(radius: 36, backgroundImage: NetworkImage(avatar)),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.initialName.isEmpty ? 'Creator #${widget.userId}' : widget.initialName,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                    ),
                    Text('@${widget.initialUsername} • ID #${widget.userId}'),
                  ],
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: following ? Colors.black12 : kBrandBlue,
                  foregroundColor: following ? Colors.black : Colors.white,
                ),
                onPressed: busy ? null : toggleFollow,
                child: Text(following ? 'Following' : 'Follow'),
              ),
            ],
          ),
          const Divider(height: 28),
          const Text('Videos', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 10),
          ...userVideos.map((v) {
            final m = v as Map;
            final vid = int.tryParse('${m['id']}') ?? 0;
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  _resolveUrl('${m['thumb_url'] ?? ''}'),
                  width: 84,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(width: 84, height: 52, color: Colors.black12),
                ),
              ),
              title: Text('${m['title'] ?? ''}'),
              subtitle: Text('${m['views'] ?? 0} views'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WatchScreen(
                    videoId: vid,
                    fallbackVideoUrl: _resolveUrl('${m['video_url'] ?? ''}'),
                    currentUser: widget.currentUser,
                  ),
                ),
              ),
            );
          }),
        ],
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
          decoration: const InputDecoration(
            hintText: 'Search ID, @username, video...',
            border: InputBorder.none,
          ),
          onSubmitted: runSearch,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          if (channels.isNotEmpty)
            const Text('Channels', style: TextStyle(fontWeight: FontWeight.w800)),
          ...channels.map((c) {
            final map = c as Map;
            final uid = int.tryParse('${map['id']}') ?? 0;
            return ListTile(
              leading: CircleAvatar(
                backgroundImage: NetworkImage(
                  _resolveUrl('${map['avatar_url'] ?? ''}').isEmpty
                      ? kDefaultAvatar
                      : _resolveUrl('${map['avatar_url'] ?? ''}'),
                ),
              ),
              title: Text('${map['full_name'] ?? ''}'),
              subtitle: Text('@${map['username'] ?? ''} • ID #$uid'),
              onTap: () => Navigator.push(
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
            );
          }),
          if (videos.isNotEmpty)
            const Text('Videos', style: TextStyle(fontWeight: FontWeight.w800)),
          ...videos.map((v) {
            final map = v as Map;
            return ListTile(
              title: Text('${map['title'] ?? ''}'),
              subtitle: Text('${map['views'] ?? 0} views'),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WatchScreen(
                    videoId: int.tryParse('${map['id']}') ?? 0,
                    fallbackVideoUrl: _resolveUrl('${map['video_url'] ?? ''}'),
                    currentUser: widget.currentUser,
                  ),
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

  const WatchScreen({
    super.key,
    required this.videoId,
    this.fallbackVideoUrl = '',
    this.currentUser,
  });

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  Map<String, dynamic>? data;
  VideoPlayerController? ctrl;
  final commentCtrl = TextEditingController();

  Timer? adTimer;
  int adSecondsLeft = 10;
  bool showAdOverlay = true;
  bool followingCreator = false;

  @override
  void initState() {
    super.initState();
    startAdCountdown();
    load();
  }

  void startAdCountdown() {
    adTimer?.cancel();
    setState(() {
      adSecondsLeft = 10;
      showAdOverlay = true;
    });
    adTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (adSecondsLeft <= 1) {
        t.cancel();
        setState(() => adSecondsLeft = 0);
      } else {
        setState(() => adSecondsLeft--);
      }
    });
  }

  Future<void> load() async {
    try {
      final res = await ApiClient.get('/api/watch.php?id=${widget.videoId}');
      if (res.statusCode == 200 && mounted) {
        final map = _safeJsonMap(res);
        final video = map['video'] as Map?;
        final url = _resolveUrl('${video?['video_url'] ?? widget.fallbackVideoUrl}');
        setState(() => data = map);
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

  Future<void> toggleFollowCreator(int creatorId) async {
    if (creatorId <= 0) return;
    if (widget.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ফলো করতে আগে Login করুন।')),
      );
      return;
    }
    final res = await ApiClient.postForm('/follow_action.php', {
      'target_id': '$creatorId',
      'action': followingCreator ? 'unfollow' : 'follow',
    });
    if (res.statusCode == 200 && mounted) {
      setState(() => followingCreator = !followingCreator);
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
    final comments = (data?['comments'] as List?) ?? [];
    final ready = ctrl?.value.isInitialized == true;
    final creatorId = int.tryParse('${video?['user_id'] ?? video?['creator_id'] ?? 0}') ?? 0;
    final username = '${video?['username'] ?? video?['creator_name'] ?? 'creator'}';
    final avatar = _resolveUrl('${video?['avatar_url'] ?? ''}').isEmpty
        ? kDefaultAvatar
        : _resolveUrl('${video?['avatar_url'] ?? ''}');

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text('${video?['title'] ?? 'Watch'}'),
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
                      ? GestureDetector(
                          onTap: () => setState(() => ctrl!.value.isPlaying ? ctrl!.pause() : ctrl!.play()),
                          child: VideoPlayer(ctrl!),
                        )
                      : const Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
                if (showAdOverlay)
                  Container(
                    color: Colors.black.withOpacity(0.92),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text('Sponsored Ad', style: TextStyle(color: Colors.white, fontSize: 12)),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: adSecondsLeft == 0 ? kBrandBlue : Colors.white24,
                              ),
                              onPressed: adSecondsLeft == 0
                                  ? () {
                                      setState(() => showAdOverlay = false);
                                      ctrl?.play();
                                    }
                                  : null,
                              child: Text(
                                adSecondsLeft == 0 ? 'Skip Ad' : 'Skip in ${adSecondsLeft}s',
                              ),
                            ),
                          ],
                        ),
                        const Text(
                          'Aura Tube 10s Pre-Roll Slot',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const Text(
                          'Adsterra / House Promo Banner',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (video != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${video['title'] ?? ''}',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      InkWell(
                        onTap: creatorId > 0
                            ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChannelProfileScreen(
                                      userId: creatorId,
                                      initialName: '${video['creator_name'] ?? username}',
                                      initialUsername: username,
                                      initialAvatar: avatar,
                                      currentUser: widget.currentUser,
                                    ),
                                  ),
                                )
                            : null,
                        child: Row(
                          children: [
                            CircleAvatar(radius: 18, backgroundImage: NetworkImage(avatar)),
                            const SizedBox(width: 8),
                            Text('@$username', style: const TextStyle(fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: followingCreator ? Colors.black12 : kBrandBlue,
                          foregroundColor: followingCreator ? Colors.black : Colors.white,
                        ),
                        onPressed: () => toggleFollowCreator(creatorId),
                        child: Text(followingCreator ? 'Following' : 'Follow'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${video['views'] ?? 0} views • Likes: ${data?['likes'] ?? 0}',
                    style: const TextStyle(color: Color(0xFF4B5563)),
                  ),
                  const SizedBox(height: 10),
                  Text('${video['description'] ?? ''}'),
                  const Divider(height: 28),
                  const Text('Comments', style: TextStyle(fontWeight: FontWeight.w800)),
                  ...comments.map((c) {
                    final map = c as Map;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${map['comment_text'] ?? map['body'] ?? ''}'),
                      subtitle: Text('@${map['username'] ?? 'user'}'),
                    );
                  }),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

void showStudioMenu(BuildContext context) {
  final items = [
    ('Analytics', '/analytics.php'),
    ('Video Analytics', '/video_analytics.php'),
    ('Monetize', '/monetize.php'),
    ('Manage Posts', '/manage_posts.php'),
    ('Download', '/download.php'),
    ('Settings', '/settings.php'),
    ('Privacy', '/privacy.php'),
    ('Preferences', '/preferences.php'),
    ('Display', '/display.php'),
    ('Language', '/language.php'),
    ('Region', '/region.php'),
    ('Admin', '/admin.php'),
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (_) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text('Aura Tube Features', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          ),
          ...items.map(
            (e) => ListTile(
              title: Text(e.$1),
              subtitle: Text(e.$2),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WebFeatureScreen(title: e.$1, path: e.$2),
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

class WebFeatureScreen extends StatelessWidget {
  final String title;
  final String path;

  const WebFeatureScreen({super.key, required this.title, required this.path});

  @override
  Widget build(BuildContext context) {
    final fullUrl = _resolveUrl(path);
    return Scaffold(
      appBar: AppBar(backgroundColor: Colors.white, title: Text(title)),
      body: FutureBuilder<http.Response>(
        future: ApiClient.get(path),
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator(color: kBrandBlue));
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Error: ${snap.error}\n\nURL: $fullUrl'),
            );
          }
          final body = snap.data?.body ?? '';
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('Endpoint: $fullUrl', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              SelectableText(
                body.length > 4000 ? body.substring(0, 4000) : body,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ],
          );
        },
      ),
    );
  }
}
