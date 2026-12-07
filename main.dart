import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

class _GameScreenState extends State<GameScreen> {
  late final WebViewController controller;

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'PostScoreAdChannel',
        onMessageReceived: (JavaScriptMessage message) {
          // AdMob interstitial hook: message.message may contain score/event data.
          // Add the AdMob SDK and show an interstitial here when ready.
          debugPrint('PostScoreAdChannel: ${message.message}');
        },
      )
      ..setBackgroundColor(const Color(0xFF323B78))
      ..loadFlutterAsset('assets/block-blast.html');
  }

  Future<bool> _handleBack() async {
    // Keep Android back from closing the game accidentally.
    // If desired later, show an in-game confirmation dialog here.
    return false;
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop) _handleBack();
        },
        child: const Scaffold(
          backgroundColor: Color(0xFF323B78),
          body: SafeArea(
            top: false,
            bottom: false,
            child: _GameWebView(),
          ),
        ),
      );
}

class _GameWebView extends StatelessWidget {
  const _GameWebView();
  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_GameScreenState>()!;
    return WebViewWidget(controller: state.controller);
  }
}
