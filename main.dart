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
  late final WebViewController controller;
  String? loadError;
  bool _webViewReady = false;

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
      if (decoded is! Map) return;
      if (decoded['type'] != 'openUrl') return;
      final rawUrl = decoded['url']?.toString() ?? '';
      final uri = Uri.tryParse(rawUrl);
      if (uri == null || uri.scheme != 'https') return;
      if (uri.host == 'play.google.com' &&
          uri.path == '/store/apps/details' &&
          (uri.queryParameters['id'] ?? '').isNotEmpty) {
        final packageId = uri.queryParameters['id']!;
        final marketUri = Uri(
          scheme: 'market',
          host: 'details',
          queryParameters: {'id': packageId},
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

  @override
  void dispose() {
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
    controller = WebViewController();
    try {
      await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
      await controller.addJavaScriptChannel(
        'PostScoreAdChannel',
        onMessageReceived: (JavaScriptMessage message) {
          // Reserved placeholder for the optional post-score ad integration.
          debugPrint('PostScoreAdChannel: ${message.message}');
        },
      );
      await controller.addJavaScriptChannel(
        'AppBridge',
        onMessageReceived: (JavaScriptMessage message) =>
            _handleBridgeMessage(message.message),
      );
      await controller.setBackgroundColor(const Color(0xFF323B78));
      await controller.loadFlutterAsset('assets/block-blast.html');
      _webViewReady = true;
    } catch (error, stack) {
      debugPrint('Block Blast asset load failed: $error');
      debugPrintStack(stackTrace: stack);
      if (mounted) setState(() => loadError = error.toString());
    }
    if (mounted) setState(() {});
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
                      child: Text(
                        'Game file load nahi ho payi. App ko rebuild karke dobara install karein.\\n\\n$loadError',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  )
                : WebViewWidget(controller: controller),
          ),
        ),
      );
}
