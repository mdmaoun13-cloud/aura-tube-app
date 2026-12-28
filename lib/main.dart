import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

const String kBaseUrl = 'https://maoun.top';
const Color kBrandBlue = Color(0xFF0035FF);
const Color kBorderGray = Color(0xFFE5E7EB);
const Color kMutedText = Color(0xFF4B5563);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AuraTubeApp());
}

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
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const AuraTubeShell(),
    );
  }
}

class AuraTubeShell extends StatefulWidget {
  const AuraTubeShell({super.key});

  @override
  State<AuraTubeShell> createState() => _AuraTubeShellState();
}

class _AuraTubeShellState extends State<AuraTubeShell> {
  int currentIndex = 0;
  String activePath = '/index.php';
  double progress = 0;
  late final WebViewController controller;

  final List<String> tabPaths = const [
    '/index.php',
    '/shorts.php',
    '/upload.php',
    '/profile.php',
  ];

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (p) => setState(() => progress = p / 100),
          onNavigationRequest: (req) {
            final uri = Uri.tryParse(req.url);
            if (uri == null) return NavigationDecision.prevent;
            if (uri.host == 'maoun.top' ||
                uri.host == 'www.maoun.top' ||
                uri.host.endsWith('.maoun.top')) {
              return NavigationDecision.navigate;
            }
            return NavigationDecision.prevent;
          },
          onPageFinished: (url) {
            setState(() => progress = 0);
            _syncTabWithUrl(url);
          },
        ),
      )
      ..loadRequest(Uri.parse('$kBaseUrl$activePath'));
  }

  void _syncTabWithUrl(String url) {
    if (url.contains('/shorts.php')) {
      setState(() => currentIndex = 1);
    } else if (url.contains('/profile.php') || url.contains('/auth.php')) {
      setState(() => currentIndex = 3);
    } else if (url.contains('/index.php')) {
      setState(() => currentIndex = 0);
    }
  }

  void _openUploadChooser() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Upload to Aura Tube',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Choose what type of video you want to upload',
                style: TextStyle(fontSize: 13, color: kMutedText),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: kBorderGray),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.loadRequest(
                          Uri.parse('$kBaseUrl/upload_short.php'),
                        );
                      },
                      child: const Column(
                        children: [
                          Text(
                            'Shorts',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Vertical reel video',
                            style: TextStyle(fontSize: 11.5, color: kMutedText),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: kBorderGray),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        controller.loadRequest(
                          Uri.parse('$kBaseUrl/upload.php'),
                        );
                      },
                      child: const Column(
                        children: [
                          Text(
                            'Long',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF111827),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Upload Long Video',
                            style: TextStyle(fontSize: 11.5, color: kMutedText),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: const BorderSide(color: kBorderGray),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF111827),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _onTabTap(int i) {
    if (i == 2) {
      _openUploadChooser();
      return;
    }
    setState(() => currentIndex = i);
    activePath = tabPaths[i];
    controller.loadRequest(Uri.parse('$kBaseUrl$activePath'));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await controller.canGoBack()) {
          await controller.goBack();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              if (progress > 0 && progress < 1)
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 2.5,
                  color: kBrandBlue,
                  backgroundColor: Colors.white,
                ),
              Expanded(child: WebViewWidget(controller: controller)),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: kBorderGray, width: 1)),
          ),
          child: BottomNavigationBar(
            currentIndex: currentIndex,
            onTap: _onTabTap,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.white,
            selectedItemColor: const Color(0xFF111827),
            unselectedItemColor: kMutedText,
            selectedFontSize: 11.5,
            unselectedFontSize: 11.5,
            elevation: 0,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_outlined, size: 22),
                activeIcon: Icon(Icons.home, size: 22),
                label: 'Home',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.movie_outlined, size: 22),
                activeIcon: Icon(Icons.movie, size: 22),
                label: 'Reels',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.add_circle_outline, size: 22),
                activeIcon: Icon(Icons.add_circle, size: 22),
                label: 'Upload',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline, size: 22),
                activeIcon: Icon(Icons.person, size: 22),
                label: 'Profile',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
