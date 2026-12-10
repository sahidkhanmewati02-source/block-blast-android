import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const BlockBlastApp());
}

class BlockBlastApp extends StatelessWidget {
  const BlockBlastApp({super.key});

  @override
  Widget build(BuildContext context) => const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: GameScreen(),
      );
}

class GameScreen extends StatefulWidget {
  const GameScreen({super.key});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late WebViewController controller;
  String? loadError;
  bool _webViewReady = false;
  bool _loading = false;
  Timer? _splashFallback;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadGame();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_webViewReady) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      controller.runJavaScript(
        'if (window.saveBlockBlastProgress) { window.saveBlockBlastProgress(); }',
      ).catchError((error) {
        debugPrint('Block Blast background save failed: $error');
      });
    }
  }

  Future<void> _handleBridgeMessage(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['type'] != 'openUrl') return;
      final uri = Uri.tryParse(decoded['url']?.toString() ?? '');
      if (uri == null || uri.scheme != 'https') return;
      if (uri.host == 'play.google.com' &&
          uri.path == '/store/apps/details' &&
          (uri.queryParameters['id'] ?? '').isNotEmpty) {
        final marketUri = Uri(
          scheme: 'market',
          host: 'details',
          queryParameters: {'id': uri.queryParameters['id']!},
        );
        if (await launchUrl(marketUri, mode: LaunchMode.externalApplication)) {
          return;
        }
      }
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      debugPrint('AppBridge openUrl failed: $error');
    }
  }

  Future<void> _hideHtmlSplash() async {
    try {
      await controller.runJavaScript(
        'if (window.bbHideSplash) { window.bbHideSplash(); }',
      );
    } catch (error) {
      debugPrint('Splash hide callback failed: $error');
    }
  }

  void _handleMainFrameError(WebResourceError error) {
    if (error.isForMainFrame == false || !mounted) return;
    _splashFallback?.cancel();
    setState(() {
      _webViewReady = false;
      _loading = false;
      loadError = error.description;
    });
  }

  @override
  void dispose() {
    _splashFallback?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (_webViewReady) {
      controller.runJavaScript(
        'if (window.saveBlockBlastProgress) { window.saveBlockBlastProgress(); }',
      ).catchError((error) {
        debugPrint('Block Blast dispose save failed: $error');
      });
    }
    super.dispose();
  }

  Future<void> _loadGame() async {
    if (_loading) return;
    _loading = true;
    _webViewReady = false;
    _splashFallback?.cancel();
    if (mounted) {
      setState(() {
        loadError = null;
      });
    }

    controller = WebViewController();
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'PostScoreAdChannel',
        onMessageReceived: (JavaScriptMessage message) {
          debugPrint('PostScoreAdChannel: ${message.message}');
        },
      );
      await controller.addJavaScriptChannel(
        'AppBridge',
        onMessageReceived: (JavaScriptMessage message) =>
            _handleBridgeMessage(message.message),
      );
      await controller.setBackgroundColor(const Color(0xFF323B78));
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (String url) {
            if (!mounted) return;
            _splashFallback?.cancel();
            setState(() {
              _webViewReady = true;
              _loading = false;
              loadError = null;
            });
            // Exact normal hide event: WebView NavigationDelegate.onPageFinished.
            _hideHtmlSplash();
          },
          onWebResourceError: _handleMainFrameError,
        ),
      );

      // Hard fallback: never wait for Firebase, Firestore, sound, or admin config.
      _splashFallback = Timer(const Duration(seconds: 3), () {
        if (!mounted) return;
        if (_webViewReady) {
          // onPageFinished normally wins this race; this is an idempotent backup.
          _hideHtmlSplash();
        } else {
          // Hide the stuck WebView splash behind a native retry screen if the
          // local asset has not finished loading by the hard 3-second deadline.
          setState(() {
            _loading = false;
            loadError ??= 'Game page did not finish loading in 3 seconds.';
          });
        }
      });

      // pubspec.yaml declares assets/block-blast.html; build.yml copies the root
      // block-blast.html into that exact asset path before flutter build.
      await controller.loadFlutterAsset('assets/block-blast.html');
    } catch (error, stack) {
      debugPrint('Block Blast asset load failed: $error');
      debugPrintStack(stackTrace: stack);
      _splashFallback?.cancel();
      if (mounted) {
        setState(() {
          loadError = error.toString();
          _loading = false;
          _webViewReady = false;
        });
      }
    }
  }

  Future<bool> _handleBack() async {
    if (!_webViewReady) return false;
    try {
      final result = await controller.runJavaScriptReturningResult(
        'window.bbHandleAndroidBack ? window.bbHandleAndroidBack() : false',
      );
      return result == true || result.toString().toLowerCase() == 'true';
    } catch (error) {
      debugPrint('Android back handling failed: $error');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _handleBack();
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF323B78),
          body: SafeArea(
            top: false,
            bottom: false,
            child: loadError != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Game load nahi ho paya. Internet ki zaroorat nahi hai; retry karein.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.white),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: _loading ? null : _loadGame,
                            child: const Text('RETRY'),
                          ),
                        ],
                      ),
                    ),
                  )
                : WebViewWidget(controller: controller),
          ),
        ),
      );
}
