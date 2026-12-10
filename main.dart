import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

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
  bool _handlingBack = false;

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
      final message = jsonDecode(raw);
      if (message is! Map) return;
      final type = message['type']?.toString();
      if (type == 'share') {
        final text = message['text']?.toString() ?? '';
        final url = message['url']?.toString() ?? '';
        final shareText = [text, url].where((v) => v.isNotEmpty).join('\n');
        if (shareText.isNotEmpty) {
          await Share.share(shareText, subject: 'SUPER BLOCK BLAST - SK STUDIO');
        }
      } else if (type == 'openUrl') {
        final rawUrl = message['url']?.toString() ?? '';
        final uri = Uri.tryParse(rawUrl);
        if (uri == null ||
            !['https', 'http', 'mailto', 'tel'].contains(uri.scheme)) {
          return;
        }
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (error) {
      debugPrint('AppBridge action failed: $error');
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
          // Existing optional post-score ad hook remains unchanged.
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
    if (!_webViewReady || _handlingBack) return true;
    _handlingBack = true;
    try {
      final result = await controller.runJavaScriptReturningResult(
        'window.skHandleAndroidBack ? window.skHandleAndroidBack() : false',
      );
      final handled = result == true ||
          result.toString().toLowerCase() == 'true';
      if (handled) return true;
      if (await controller.canGoBack()) {
        await controller.goBack();
        return true;
      }
      await SystemNavigator.pop();
      return true;
    } catch (error) {
      debugPrint('Android back handling failed: $error');
      return false;
    } finally {
      _handlingBack = false;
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
                        'Game file load nahi ho payi. App ko rebuild karke dobara install karein.\n\n$loadError',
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
