// DocBrowserPage — small WebView used to display the project's
// public-facing pages (privacy policy, support) from the game menu.
//
// Distinct from BrowserShellPage:
//   • Always shows an AppBar with a back button.
//   • No file picker, no third-party cookies, no immersive mode.
//   • Catches the `onWebResourceError` and shows a friendly retry UI.

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../core/theme.dart';

class DocBrowserPage extends StatefulWidget {
  const DocBrowserPage({
    super.key,
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  @override
  State<DocBrowserPage> createState() => _DocBrowserPageState();
}

class _DocBrowserPageState extends State<DocBrowserPage> {
  late final WebViewController _wv;
  bool _busy = true;
  bool _broken = false;

  @override
  void initState() {
    super.initState();
    _wv = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.roadDark)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) {
            setState(() {
              _busy = true;
              _broken = false;
            });
          }
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _busy = false);
        },
        onWebResourceError: (_) {
          if (mounted) {
            setState(() {
              _busy = false;
              _broken = true;
            });
          }
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  void _retry() {
    setState(() {
      _busy = true;
      _broken = false;
    });
    _wv.loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.roadDark,
      appBar: AppBar(
        backgroundColor: AppColors.panel,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(widget.title, style: AppTheme.title(18)),
      ),
      body: Stack(
        children: [
          if (!_broken) WebViewWidget(controller: _wv),
          if (_busy && !_broken)
            const Center(
              child: CircularProgressIndicator(color: AppColors.green),
            ),
          if (_broken)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded,
                        color: AppColors.textMuted, size: 56),
                    const SizedBox(height: 14),
                    Text(
                      'Could not load the page',
                      textAlign: TextAlign.center,
                      style: AppTheme.title(16, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 18),
                    ElevatedButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text('Retry',
                          style: AppTheme.title(15, color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                      ),
                      onPressed: _retry,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
