// BrowserShellPage — a full-screen WebView wrapper for the partner
// URL returned by the beacon endpoint.
//
// The page bundles every Android quirk-fix the gray flow needs:
//
//   • Status bar overlap (portrait only) — applied as content padding.
//   • Camera-notch landscape — applied as left/right padding.
//   • Keyboard-on-input fix — `adjustResize` (manifest) +
//     `resizeToAvoidBottomInset:false` + JS that scrolls the focused
//     element into view *with `behavior:'auto'`* (smooth conflicts
//     with the keyboard animation on Android).
//   • Safe-area kill — sets `--safe-area-inset-*` to zero and
//     forces `viewport-fit=contain`. Re-applied after SPA route
//     changes (pushState/replaceState/popstate).
//   • Too-many-redirects loop — retries from the last main-frame URL
//     up to three times before falling back to the offline screen.
//   • Push deep-link warm reload — the WebView swaps its source URL
//     when `PushRelay.onInboundUrl` fires.
//   • Connectivity drop — listens to LinkProbe.changes and instantly
//     transitions to OfflineNoticePage.

import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../core/theme.dart';
import '../runtime/link_probe.dart';
import '../runtime/net_dispatcher.dart';
import '../runtime/push_relay.dart';
import '../runtime/store_box.dart';
import 'offline_notice_page.dart';

/// Stub used by the deferred import in `boot_gate_page.dart`. The body
/// can be expanded later if we ever need to pre-warm the platform
/// view ahead of navigation.
Future<void> warmupBrowserShell() async {}

class BrowserShellPage extends StatefulWidget {
  const BrowserShellPage({
    super.key,
    required this.url,
    required this.store,
    required this.pushRelay,
    required this.linkProbe,
  });

  final String url;
  final StoreBox store;
  final PushRelay pushRelay;
  final LinkProbe linkProbe;

  @override
  State<BrowserShellPage> createState() => _BrowserShellPageState();
}

class _BrowserShellPageState extends State<BrowserShellPage>
    with WidgetsBindingObserver {
  late final WebViewController _wv;
  bool _busy = true;
  bool _offlineRouted = false;

  StreamSubscription<List<ConnectivityResult>>? _radioSub;

  String? _lastMainFrameUrl;
  int _redirectRetries = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();

    _wv = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(netDispatcher.userAgent)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _busy = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _busy = false);
          _redirectRetries = 0;
          _injectSafeAreaKill();
          _injectKeyboardScroll();
        },
        onWebResourceError: _onResourceError,
        onNavigationRequest: _onNavigationRequest,
      ))
      ..enableZoom(false);

    _wireAndroidPlatform();
    _wv.loadRequest(Uri.parse(widget.url));

    widget.pushRelay.onInboundUrl = (url) {
      if (!mounted) return;
      _wv.loadRequest(Uri.parse(url));
    };

    _radioSub = widget.linkProbe.changes.listen((results) {
      if (results.every((r) => r == ConnectivityResult.none)) {
        _kickOfflineSoon();
      }
    });
  }

  void _wireAndroidPlatform() {
    if (!Platform.isAndroid) return;
    if (_wv.platform is! AndroidWebViewController) return;
    final controller = _wv.platform as AndroidWebViewController;

    // Auto-play partner videos without requiring a tap.
    controller.setMediaPlaybackRequiresUserGesture(false);

    // File / image upload from inputs.
    controller.setOnShowFileSelector(_pickFiles);

    // Most affiliate sites set 3rd-party cookies for tracking.
    final cm = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cm.setAcceptThirdPartyCookies(controller, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final res = await FilePicker.platform.pickFiles(
        allowMultiple: params.mode == FileSelectorMode.openMultiple,
        type: FileType.any,
      );
      if (res == null) return const [];
      return res.files
          .where((f) => f.path != null)
          .map((f) => Uri.file(f.path!).toString())
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Future<NavigationDecision> _onNavigationRequest(
      NavigationRequest req) async {
    final uri = Uri.tryParse(req.url);
    if (uri == null) return NavigationDecision.prevent;

    const allowed = {'http', 'https', 'about', 'data', 'blob'};
    if (allowed.contains(uri.scheme)) {
      if (req.isMainFrame) _lastMainFrameUrl = req.url;
      return NavigationDecision.navigate;
    }

    // intent://, tel://, mailto://, market:// — defer to the OS.
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    return NavigationDecision.prevent;
  }

  void _onResourceError(WebResourceError err) {
    if (err.isForMainFrame != true) return;

    final desc = err.description.toLowerCase();
    final loop = desc.contains('too_many_redirects') ||
        desc.contains('too many redirects') ||
        err.errorCode == -1007 ||
        err.errorCode == -9;

    if (loop && _lastMainFrameUrl != null && _redirectRetries < 3) {
      _redirectRetries++;
      _wv.loadRequest(Uri.parse(_lastMainFrameUrl!));
      return;
    }
    _kickOfflineSoon();
  }

  Future<void> _kickOfflineSoon() async {
    if (_offlineRouted) return;
    final radio = await widget.linkProbe.hasNetworkRadio();
    if (radio) return;
    final liveUrl = await _wv.currentUrl() ?? widget.url;
    if (!mounted) return;
    _offlineRouted = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => OfflineNoticePage(
          rebuilder: (_) => BrowserShellPage(
            url: liveUrl,
            store: widget.store,
            pushRelay: widget.pushRelay,
            linkProbe: widget.linkProbe,
          ),
        ),
      ),
    );
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _enterImmersive();
  }

  @override
  void dispose() {
    _radioSub?.cancel();
    widget.pushRelay.onInboundUrl = null;
    WidgetsBinding.instance.removeObserver(this);
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    super.dispose();
  }

  Future<bool> _onBackInvoked() async {
    if (await _wv.canGoBack()) {
      await _wv.goBack();
    }
    // Always swallow the back press — never let it close the app.
    return false;
  }

  // ── JS injections ────────────────────────────────────────────────

  void _injectKeyboardScroll() {
    _wv.runJavaScript('''
(function() {
  if (window.__cfKbHook) return;
  window.__cfKbHook = true;
  var inputTags = ['INPUT', 'TEXTAREA', 'SELECT'];
  function isField(el) {
    return el && (inputTags.indexOf(el.tagName) !== -1 || el.isContentEditable);
  }
  function lift() {
    var el = document.activeElement;
    if (!isField(el)) return;
    var vp = window.visualViewport;
    if (vp) {
      var r = el.getBoundingClientRect();
      var bottomLimit = vp.offsetTop + vp.height - 24;
      if (r.bottom > bottomLimit || r.top < vp.offsetTop) {
        el.scrollIntoView({ behavior: 'auto', block: 'nearest' });
      }
    } else {
      el.scrollIntoView({ behavior: 'auto', block: 'nearest' });
    }
  }
  document.addEventListener('focusin', function(e) {
    // 350ms gives the keyboard animation time to finish — earlier
    // values race with it and cause visible jitter on Android.
    if (isField(e.target)) setTimeout(lift, 350);
  });
  if (window.visualViewport) {
    var prev = window.visualViewport.height;
    window.visualViewport.addEventListener('resize', function() {
      var h = window.visualViewport.height;
      if (h < prev) setTimeout(lift, 120);
      prev = h;
    });
  }
})();
''');
  }

  void _injectSafeAreaKill() {
    _wv.runJavaScript(r'''
(function() {
  if (window.__cfSAreaPump) return;
  window.__cfSAreaPump = true;

  var ID = '__cf_sarea';
  var CSS =
    ':root{' +
      '--safe-area-inset-top:0px!important;' +
      '--safe-area-inset-right:0px!important;' +
      '--safe-area-inset-bottom:0px!important;' +
      '--safe-area-inset-left:0px!important;' +
      '--sat:0px!important;--sar:0px!important;' +
      '--sab:0px!important;--sal:0px!important;' +
    '}' +
    'html,body,#__nuxt,#__layout,#app,#root{' +
      'padding-top:0!important;padding-left:0!important;' +
      'padding-right:0!important;margin-top:0!important;}';

  function kbOpen() {
    if (!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply() {
    if (kbOpen()) return;
    var head = document.head || document.documentElement;
    if (!head) return;
    var meta = document.querySelector('meta[name="viewport"]');
    if (meta && !/viewport-fit\s*=\s*contain/i.test(meta.getAttribute('content') || '')) {
      var content = (meta.getAttribute('content') || '')
        .replace(/,?\s*viewport-fit\s*=\s*\w+/ig, '').trim();
      meta.setAttribute('content', content + (content ? ', ' : '') + 'viewport-fit=contain');
    }
    var st = document.getElementById(ID);
    if (!st) {
      st = document.createElement('style');
      st.id = ID;
      head.appendChild(st);
    }
    if (st.textContent !== CSS) st.textContent = CSS;
  }
  apply();
  ['pushState', 'replaceState'].forEach(function(name) {
    var orig = history[name];
    history[name] = function() {
      var ret = orig.apply(this, arguments);
      setTimeout(apply, 80);
      setTimeout(apply, 380);
      return ret;
    };
  });
  window.addEventListener('popstate', function() { setTimeout(apply, 80); });
  setInterval(apply, 2400);
})();
''');
  }

  // ── Build ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) await _onBackInvoked();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        // resizeToAvoidBottomInset MUST stay false — `adjustResize` in
        // the manifest is what actually resizes the WebView. If both
        // are active, the page jumps when the keyboard appears.
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            LayoutBuilder(builder: (context, _) {
              final mq = MediaQuery.of(context);
              final landscape = mq.orientation == Orientation.landscape;
              final padding = landscape
                  ? EdgeInsets.only(
                      left: mq.viewPadding.left,
                      right: mq.viewPadding.right,
                    )
                  : EdgeInsets.only(top: mq.viewPadding.top);
              return Padding(
                padding: padding,
                child: WebViewWidget(controller: _wv),
              );
            }),
            if (_busy)
              const _BusyVeil(),
          ],
        ),
      ),
    );
  }
}

class _BusyVeil extends StatelessWidget {
  const _BusyVeil();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black.withValues(alpha: 0.55),
      child: const Center(
        child: SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            strokeWidth: 3,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.green),
          ),
        ),
      ),
    );
  }
}
