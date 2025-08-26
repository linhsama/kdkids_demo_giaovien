import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter_plus/webview_flutter_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

// Constants
const String defaultLogoPath = 'assets/images/logo.png';
const String defaultUrl = 'http://kdkids.ddns.net/kdkids_demo';
const String fallbackUrl = 'http://kdkids.ddns.net/kdkids_demo';
const String appVersion = '17-06-2025';
const String defaultPasscode = '1412';

// Utility for theme-related colors
class ThemeUtils {
  static Color getTextColor(BuildContext context) {
    final isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    return isDark ? CupertinoColors.white : CupertinoColors.black;
  }

  static List<Color> getGradientColors(BuildContext context) {
    final isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    return isDark
        ? [
            CupertinoColors.systemGrey6,
            CupertinoColors.systemPurple.withValues(alpha: 0.2),
            CupertinoColors.black.withValues(alpha: 0.9),
          ]
        : [
            CupertinoColors.systemGrey6,
            CupertinoColors.systemYellow.withValues(alpha: 0.2),
            CupertinoColors.white.withValues(alpha: 0.9),
          ];
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Enforce portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  // Set fullscreen mode
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      title: 'KDKids Staff',
      debugShowCheckedModeBanner: false,
      theme: CupertinoThemeData(
        brightness: MediaQuery.of(context).platformBrightness,
        primaryColor: CupertinoColors.activeBlue,
        textTheme: CupertinoTextThemeData(
          textStyle: TextStyle(
            fontFamily: 'SF Pro',
            fontSize: 17,
            letterSpacing: -0.4,
            color: ThemeUtils.getTextColor(context),
          ),
        ),
      ),
      home: const WebViewScreen(),
    );
  }
}

class WebViewScreen extends StatefulWidget {
  const WebViewScreen({super.key});

  @override
  State<WebViewScreen> createState() => _WebViewScreenState();
}

class _WebViewScreenState extends State<WebViewScreen> {
  WebViewControllerPlus? _controller;
  final ValueNotifier<bool> _isLoading = ValueNotifier(true);
  final ValueNotifier<String> _url = ValueNotifier(defaultUrl);
  String _passcode = defaultPasscode;
  int _passcodeAttempts = 0;
  String? _webViewError;
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _passcodeController = TextEditingController();
  final TextEditingController _newPasscodeController = TextEditingController();
  final TextEditingController _confirmPasscodeController =
      TextEditingController();

  @override
  void initState() {
    super.initState();
    // Load preferences and initialize WebView sequentially
    Future.microtask(() async {
      try {
        await _loadPreferences();
        _initWebView();
      } catch (e) {
        print('Error initializing WebView: $e');
        setState(() => _webViewError = 'Failed to initialize WebView');
      }
    });
  }

  void _initWebView() {
    print('Initializing WebView with URL: ${_url.value}');
    setState(() {
      _controller = WebViewControllerPlus()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (url) {
              print('Page started: $url');
              _isLoading.value = true;
              _webViewError = null;
            },
            onPageFinished: (url) {
              print('Page finished: $url');
              _isLoading.value = false;
            },
            onWebResourceError: (error) {
              print('WebView error: ${error.description}');
              _isLoading.value = false;
              if (mounted) {
                setState(() => _webViewError = error.description);
                if (_url.value == defaultUrl) {
                  print('Retrying with fallback URL: $fallbackUrl');
                  _url.value = fallbackUrl;
                  _controller!.loadRequest(Uri.parse(fallbackUrl));
                }
              }
            },
          ),
        );
    });

    _controller!.loadRequest(Uri.parse(_url.value)).catchError((e) {
      print('Error loading URL: $e');
      setState(() => _webViewError = 'Failed to load URL');
    });
  }

  Future<void> _loadPreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUrl = prefs.getString('url');
      final savedPasscode = prefs.getString('passcode');
      setState(() {
        _url.value = (savedUrl?.isNotEmpty == true &&
                Uri.tryParse(savedUrl!)?.hasScheme == true)
            ? savedUrl
            : defaultUrl;
        _passcode = savedPasscode?.isNotEmpty == true
            ? savedPasscode!
            : defaultPasscode;
        _urlController.text = _url.value;
      });
      print('Loaded preferences: URL=${_url.value}, Passcode=$_passcode');
    } catch (e) {
      print('Error loading preferences: $e');
      setState(() {
        _url.value = defaultUrl;
        _passcode = defaultPasscode;
        _urlController.text = _url.value;
      });
    }
  }

  Future<void> _savePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('url', _url.value);
      await prefs.setString('passcode', _passcode);
      print('Saved preferences: URL=${_url.value}, Passcode=$_passcode');
    } catch (e) {
      print('Error saving preferences: $e');
    }
  }

  Future<void> _refreshWebView() async {
    if (_controller != null) {
      _isLoading.value = true;
      try {
        await _controller!.reload();
      } catch (e) {
        print('Error refreshing WebView: $e');
        _isLoading.value = false;
        setState(() => _webViewError = 'Failed to refresh page');
      }
    }
  }

  void _updateUrl() {
    final newUrl =
        _urlController.text.isNotEmpty ? _urlController.text : defaultUrl;
    if (Uri.tryParse(newUrl)?.hasScheme ?? false) {
      setState(() => _url.value = newUrl);
      _controller?.loadRequest(Uri.parse(newUrl)).catchError((e) {
        print('Error updating URL: $e');
        setState(() => _webViewError = 'Failed to load new URL');
      });
      _savePreferences();
      HapticFeedback.lightImpact();
    } else {
      _showErrorDialog('URL không hợp lệ');
    }
  }

  void _showErrorDialog(String message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Lỗi'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showPasscodeDialog() {
    if (_passcodeAttempts >= 5) {
      _showErrorDialog('Quá số lần thử. Vui lòng thử lại sau.');
      return;
    }
    showCupertinoDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Nhập mật mã'),
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: CupertinoTextField(
            controller: _passcodeController,
            obscureText: true,
            keyboardType: TextInputType.number,
            placeholder: 'Mật mã',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18),
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () {
              _passcodeController.clear();
              Navigator.pop(context);
            },
            child: const Text('Hủy'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              if (_passcodeController.text == _passcode) {
                _passcodeAttempts = 0;
                HapticFeedback.lightImpact();
                Navigator.pop(context);
                _showSettingsMenu();
              } else {
                setState(() => _passcodeAttempts++);
                _showErrorDialog('Mật mã không đúng');
                _passcodeController.clear();
              }
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showChangePasscodeDialog() {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Đổi mật mã'),
        content: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoTextField(
                controller: _newPasscodeController,
                obscureText: true,
                keyboardType: TextInputType.number,
                placeholder: 'Mật mã mới',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemBackground,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 12),
              CupertinoTextField(
                controller: _confirmPasscodeController,
                obscureText: true,
                keyboardType: TextInputType.number,
                placeholder: 'Xác nhận mật mã',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
                decoration: BoxDecoration(
                  color: CupertinoColors.systemBackground,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ],
          ),
        ),
        actions: [
          CupertinoDialogAction(
            onPressed: () {
              _newPasscodeController.clear();
              _confirmPasscodeController.clear();
              Navigator.pop(context);
            },
            child: const Text('Hủy'),
          ),
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () {
              if (_newPasscodeController.text ==
                      _confirmPasscodeController.text &&
                  _newPasscodeController.text.isNotEmpty) {
                setState(() => _passcode = _newPasscodeController.text);
                _savePreferences();
                HapticFeedback.lightImpact();
                Navigator.pop(context);
                _showSuccessDialog('Đã cập nhật mật mã');
              } else {
                _showErrorDialog('Mật mã không khớp hoặc rỗng');
              }
              _newPasscodeController.clear();
              _confirmPasscodeController.clear();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog(String message) {
    showCupertinoDialog(
      context: context,
      builder: (context) => CupertinoAlertDialog(
        title: const Text('Thành công'),
        content: Text(message),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showSettingsMenu() {
    final isDark = MediaQuery.of(context).platformBrightness == Brightness.dark;
    showCupertinoModalPopup(
      context: context,
      builder: (context) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            color: isDark
                ? CupertinoColors.systemPurple.withValues(alpha: 0.4)
                : CupertinoColors.systemYellow.withValues(alpha: 0.3),
            height: MediaQuery.of(context).size.height * 0.5,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 36,
                    height: 5,
                    decoration: BoxDecoration(
                      color: CupertinoColors.systemGrey4,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Image.asset(
                      defaultLogoPath,
                      height: 48,
                      semanticLabel: 'Logo ứng dụng',
                    ),
                  ),
                  Expanded(
                    child: CupertinoListSection.insetGrouped(
                      backgroundColor: Colors.transparent,
                      children: [
                        CupertinoListTile(
                          leading: const Icon(
                            CupertinoIcons.arrow_clockwise,
                            size: 24,
                          ),
                          title: const Text('Tải lại trang'),
                          onTap: () {
                            _refreshWebView();
                            Navigator.pop(context);
                          },
                        ),
                        CupertinoListTile(
                          leading: const Icon(CupertinoIcons.gear, size: 24),
                          title: const Text('Cấu hình URL'),
                          onTap: () {
                            showCupertinoDialog(
                              context: context,
                              builder: (context) => CupertinoAlertDialog(
                                title: const Text('Cấu hình URL'),
                                content: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                  ),
                                  child: CupertinoTextField(
                                    controller: _urlController,
                                    placeholder: 'Nhập URL',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 18),
                                    decoration: BoxDecoration(
                                      color: CupertinoColors.systemBackground,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                                actions: [
                                  CupertinoDialogAction(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text('Hủy'),
                                  ),
                                  CupertinoDialogAction(
                                    isDefaultAction: true,
                                    onPressed: () {
                                      _updateUrl();
                                      Navigator.pop(context);
                                      _showSuccessDialog('Đã cập nhật URL');
                                    },
                                    child: const Text('Lưu'),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        CupertinoListTile(
                          leading: const Icon(CupertinoIcons.lock, size: 24),
                          title: const Text('Đổi mật mã'),
                          onTap: () {
                            Navigator.pop(context);
                            _showChangePasscodeDialog();
                          },
                        ),
                        CupertinoListTile(
                          leading: const Icon(CupertinoIcons.info, size: 24),
                          title: const Text('Phiên bản'),
                          trailing: Text(
                            appVersion,
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).then((_) => _passcodeController.clear());
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemBackground,
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: ThemeUtils.getGradientColors(context),
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
            child: _webViewError != null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          CupertinoIcons.exclamationmark_triangle,
                          color: CupertinoColors.destructiveRed,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Lỗi kết nối: $_webViewError',
                          style: const TextStyle(
                            fontSize: 20,
                            color: CupertinoColors.destructiveRed,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'URL: ${_url.value}',
                          style: const TextStyle(
                            fontSize: 16,
                            color: CupertinoColors.systemGrey,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        CupertinoButton.filled(
                          onPressed: _refreshWebView,
                          child: const Text(
                            'Thử lại',
                            style: TextStyle(fontSize: 16),
                          ),
                        ),
                      ],
                    ),
                  )
                : _controller == null
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SpinKitDoubleBounce(
                              color: CupertinoColors.activeBlue,
                              size: 32,
                            ),
                            SizedBox(height: 16),
                            Text(
                              'Đang tải cấu hình...',
                              style: TextStyle(
                                fontSize: 16,
                                color: CupertinoColors.systemGrey,
                              ),
                            ),
                          ],
                        ),
                      )
                    : CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: SizedBox(
                              height: MediaQuery.of(context).size.height,
                              child: WebViewWidget(controller: _controller!),
                            ),
                          ),
                        ],
                      ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              bottom: false,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  _showPasscodeDialog();
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: ThemeUtils.getTextColor(context).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    CupertinoIcons.settings,
                    size: 18,
                    color: CupertinoColors.activeBlue,
                  ),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: _isLoading,
            builder: (context, isLoading, _) {
              return isLoading
                  ? Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const SpinKitDoubleBounce(
                          color: CupertinoColors.activeBlue,
                          size: 20,
                        ),
                      ),
                    )
                  : const SizedBox.shrink();
            },
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    _passcodeController.dispose();
    _newPasscodeController.dispose();
    _confirmPasscodeController.dispose();
    _isLoading.dispose();
    _url.dispose();
    super.dispose();
  }
}
