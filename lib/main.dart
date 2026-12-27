import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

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

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;
  Map<String, dynamic>? currentUser;

  void _openUploadSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => UploadInfoSheet(user: currentUser),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeFeedTab(),
      const ShortsTab(),
      ProfileTab(
        user: currentUser,
        onAuthChanged: (u) => setState(() => currentUser = u),
      ),
    ];

    return Scaffold(
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: kBrandBlue.withOpacity(0.12),
        selectedIndex: index,
        onDestinationSelected: (i) {
          if (i == 2) {
            _openUploadSheet();
            return;
          }
          setState(() => index = i == 3 ? 2 : i);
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

String _resolveUrl(String raw) {
  if (raw.isEmpty) return '';
  if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
  return '$kBaseUrl/${raw.startsWith('/') ? raw.substring(1) : raw}';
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
    throw const FormatException(
      'InfinityFree security challenge (aes.js) returned HTML instead of JSON.',
    );
  }
  final decoded = jsonDecode(res.body);
  if (decoded is Map<String, dynamic>) return decoded;
  if (decoded is Map) return Map<String, dynamic>.from(decoded);
  throw const FormatException('Invalid JSON object.');
}

class HomeFeedTab extends StatefulWidget {
  const HomeFeedTab({super.key});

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
  bool blockedByHost = false;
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
      blockedByHost = false;
    });
    try {
      final res = await http
          .get(
            Uri.parse(
              '$kBaseUrl/api/feed.php?cat=${Uri.encodeComponent(cat)}',
            ),
          )
          .timeout(const Duration(seconds: 15));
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
    } on FormatException catch (e) {
      blockedByHost = _isBotChallenge(e.message) || e.message.contains('aes.js');
      errorMsg = blockedByHost
          ? 'InfinityFree ফ্রি হোস্টিংয়ের aes.js চ্যালেঞ্জ API কল আটকে দিচ্ছে। অ্যাপ থেকে সরাসরি JSON পেতে API অন্য হোস্টিং বা Cloudflare/API-friendly এন্ডপয়েন্টে নিতে হবে।'
          : e.message;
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
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Aura Tube',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: Colors.black,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, color: Colors.black),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SearchScreen()),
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
                ? const Center(
                    child: CircularProgressIndicator(color: kBrandBlue),
                  )
                : RefreshIndicator(
                    color: kBrandBlue,
                    onRefresh: fetchFeed,
                    child: errorMsg != null
                        ? ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              Text(
                                errorMsg!,
                                style: const TextStyle(height: 1.45),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: kBrandBlue,
                                ),
                                onPressed: fetchFeed,
                                child: const Text('Retry'),
                              ),
                            ],
                          )
                        : videos.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 120),
                                  Center(child: Text('No videos found')),
                                ],
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: videos.length,
                                itemBuilder: (_, i) {
                                  final v = videos[i] as Map;
                                  final thumb =
                                      _resolveUrl('${v['thumb_url'] ?? ''}');
                                  final videoUrl =
                                      _resolveUrl('${v['video_url'] ?? ''}');
                                  final vid = int.tryParse('${v['id']}') ?? 0;
                                  return InkWell(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => WatchScreen(
                                          videoId: vid,
                                          fallbackVideoUrl: videoUrl,
                                        ),
                                      ),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.only(bottom: 16),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: AspectRatio(
                                              aspectRatio: 16 / 9,
                                              child: thumb.isEmpty
                                                  ? Container(
                                                      color: Colors.black12,
                                                    )
                                                  : Image.network(
                                                      thumb,
                                                      fit: BoxFit.cover,
                                                      errorBuilder:
                                                          (_, __, ___) =>
                                                              Container(
                                                                color:
                                                                    Colors
                                                                        .black,
                                                              ),
                                                    ),
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            '${v['title'] ?? ''}',
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          Text(
                                            '${v['creator_name'] ?? 'Creator'} • ${v['views'] ?? 0} views',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: Color(0xFF4B5563),
                                            ),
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

class ShortsTab extends StatefulWidget {
  const ShortsTab({super.key});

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
      final res =
          await http.get(Uri.parse('$kBaseUrl/api/feed.php?cat=All'));
      if (res.statusCode == 200) {
        final j = _safeJsonMap(res);
        final list = (j['videos'] as List?) ?? [];
        shorts = list
            .where((v) => '${(v as Map)['is_short'] ?? '0'}' == '1')
            .toList();
        if (shorts.isEmpty) shorts = list;
      }
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: kBrandBlue),
      );
    }
    if (shorts.isEmpty) {
      return const Center(child: Text('No shorts available'));
    }
    return PageView.builder(
      scrollDirection: Axis.vertical,
      itemCount: shorts.length,
      itemBuilder: (_, i) {
        final v = shorts[i] as Map;
        final url = _resolveUrl('${v['video_url'] ?? ''}');
        return ShortVideoItem(
          title: '${v['title'] ?? ''}',
          creator: '${v['creator_name'] ?? 'Creator'}',
          videoUrl: url,
        );
      },
    );
  }
}

class ShortVideoItem extends StatefulWidget {
  final String title;
  final String creator;
  final String videoUrl;

  const ShortVideoItem({
    super.key,
    required this.title,
    required this.creator,
    required this.videoUrl,
  });

  @override
  State<ShortVideoItem> createState() => _ShortVideoItemState();
}

class _ShortVideoItemState extends State<ShortVideoItem> {
  VideoPlayerController? ctrl;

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
            Center(
              child: AspectRatio(
                aspectRatio: ctrl!.value.aspectRatio,
                child: VideoPlayer(ctrl!),
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.creator,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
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

class UploadInfoSheet extends StatelessWidget {
  final Map<String, dynamic>? user;

  const UploadInfoSheet({super.key, this.user});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Upload Video',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          Text(
            user == null
                ? 'ফাইল পিকার দিয়ে সরাসরি ভিডিও আপলোডের আগে Profile ট্যাব থেকে লগইন/সাইন আপ করুন। ওয়েব আপলোড পেজ: $kBaseUrl/upload.php'
                : 'Logged in as ${user!['username'] ?? user!['email']}. Web upload: $kBaseUrl/upload.php',
            style: const TextStyle(color: Color(0xFF4B5563)),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kBrandBlue),
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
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
  final nameCtrl = TextEditingController();
  final userCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  bool isSignUp = false;
  bool busy = false;
  String? msg;

  Future<void> submitAuth() async {
    setState(() {
      busy = true;
      msg = null;
    });
    try {
      final body = isSignUp
          ? {
              'action': 'register',
              'full_name': nameCtrl.text.trim(),
              'username': userCtrl.text.trim(),
              'email': emailCtrl.text.trim(),
              'password': passCtrl.text,
            }
          : {
              'action': 'login',
              'email': emailCtrl.text.trim(),
              'password': passCtrl.text,
            };

      final res = await http
          .post(Uri.parse('$kBaseUrl/api/auth.php'), body: body)
          .timeout(const Duration(seconds: 15));

      final j = _safeJsonMap(res);
      if (j['ok'] == true && j['user'] is Map) {
        widget.onAuthChanged(Map<String, dynamic>.from(j['user'] as Map));
      } else {
        msg = '${j['error'] ?? (isSignUp ? 'Sign up failed' : 'Login failed')}';
      }
    } on FormatException catch (e) {
      msg = e.message.contains('aes.js')
          ? 'InfinityFree security challenge (aes.js) ব্লক করছে। ব্রাউজারে $kBaseUrl খুলুন বা API অন্য হোস্টিংয়ে নিন।'
          : e.message;
    } catch (e) {
      msg = '$e';
    }
    if (mounted) setState(() => busy = false);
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
      return Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text(
            'Profile',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${u['full_name'] ?? 'Creator'}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text('@${u['username'] ?? ''} • ID #${u['id'] ?? ''}'),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () => widget.onAuthChanged(null),
                child: const Text('Logout'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(
          isSignUp ? 'Create account' : 'Sign in',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Sign in')),
              ButtonSegment(value: true, label: Text('Sign up')),
            ],
            selected: {isSignUp},
            onSelectionChanged: (s) => setState(() {
              isSignUp = s.first;
              msg = null;
            }),
          ),
          const SizedBox(height: 18),
          if (isSignUp) ...[
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: userCtrl,
              decoration: const InputDecoration(labelText: 'Username'),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: emailCtrl,
            decoration: InputDecoration(
              labelText: isSignUp ? 'Email' : 'Email or Username',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: passCtrl,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          if (msg != null) ...[
            const SizedBox(height: 12),
            Text(msg!, style: const TextStyle(color: Colors.red, height: 1.4)),
          ],
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: kBrandBlue),
              onPressed: busy ? null : submitAuth,
              child: Text(
                busy
                    ? (isSignUp ? 'Creating account...' : 'Signing in...')
                    : (isSignUp ? 'Sign up' : 'Sign in'),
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
  List<dynamic> channels = [];
  List<dynamic> videos = [];

  Future<void> runSearch(String q) async {
    if (q.trim().isEmpty) return;
    try {
      final res = await http.get(
        Uri.parse(
          '$kBaseUrl/api/search.php?q=${Uri.encodeComponent(q.trim())}',
        ),
      );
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
            const Text(
              'Channels',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ...channels.map((c) {
            final map = c as Map;
            return ListTile(
              title: Text('${map['full_name'] ?? ''}'),
              subtitle: Text('@${map['username'] ?? ''} • ID #${map['id']}'),
            );
          }),
          if (videos.isNotEmpty)
            const Text(
              'Videos',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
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

  const WatchScreen({
    super.key,
    required this.videoId,
    this.fallbackVideoUrl = '',
  });

  @override
  State<WatchScreen> createState() => _WatchScreenState();
}

class _WatchScreenState extends State<WatchScreen> {
  Map<String, dynamic>? data;
  VideoPlayerController? ctrl;
  final commentCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final res = await http.get(
        Uri.parse('$kBaseUrl/api/watch.php?id=${widget.videoId}'),
      );
      if (res.statusCode == 200 && mounted) {
        final map = _safeJsonMap(res);
        final video = map['video'] as Map?;
        final url = _resolveUrl(
          '${video?['video_url'] ?? widget.fallbackVideoUrl}',
        );
        setState(() => data = map);
        if (url.isNotEmpty && ctrl == null) {
          ctrl = VideoPlayerController.networkUrl(Uri.parse(url))
            ..initialize().then((_) {
              if (mounted) {
                ctrl?.play();
                setState(() {});
              }
            });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    ctrl?.dispose();
    commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = data?['video'] as Map?;
    final comments = (data?['comments'] as List?) ?? [];
    final ready = ctrl?.value.isInitialized == true;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text('${video?['title'] ?? 'Watch'}'),
      ),
      body: ListView(
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: ready
                  ? GestureDetector(
                      onTap: () => setState(
                        () => ctrl!.value.isPlaying
                            ? ctrl!.pause()
                            : ctrl!.play(),
                      ),
                      child: VideoPlayer(ctrl!),
                    )
                  : const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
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
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '@${video['username'] ?? video['creator_name'] ?? 'creator'} • ${video['views'] ?? 0} views • Likes: ${data?['likes'] ?? 0}',
                  ),
                  const SizedBox(height: 12),
                  Text('${video['description'] ?? ''}'),
                  const Divider(height: 28),
                  const Text(
                    'Comments',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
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
