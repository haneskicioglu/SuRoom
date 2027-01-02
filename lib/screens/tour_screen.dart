import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter/services.dart';
import '../app_colors.dart';

class WebPageScreen extends StatefulWidget {
  const WebPageScreen({super.key});

  @override
  State<WebPageScreen> createState() => _WebPageScreenState();
}

class _WebPageScreenState extends State<WebPageScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _isOffline = false; // offline
  bool _isInitialized = false;
  String _title = '';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) {
              setState(() => _isLoading = false);
            }
          },
          // offline: the page itself could not be opened
          onWebResourceError: (error) {
            if (error.isForMainFrame == false || error.errorCode == -999) {
              return;
            }
            if (mounted) {
              setState(() {
                _isLoading = false;
                _isOffline = true;
              });
            }
          },
        ),
      );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      final args =
      ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      final String url = args?['url'] ?? '';
      _title = args?['title'] ?? '';
      if (url.isNotEmpty) {
        _controller.loadRequest(Uri.parse(url));
      }
      _isInitialized = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 80,
        backgroundColor: AppColors.blueBackground,
        surfaceTintColor: AppColors.blueBackground,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: AppColors.blueBackground,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        ),
        title: Text(
          _title,
          style: TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w700,
            color: AppColors.dark,
          ),
        ),
        leading: Row(
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back_ios_new,
                  color: AppColors.dark, size: 22),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),
          // offline
          if (_isOffline)
            Container(
              color: AppColors.blueBackground,
              alignment: Alignment.center,
              padding: const EdgeInsets.all(24),
              child: Text(
                'You are offline.\n'
                    'The virtual tour cannot be opened without an internet connection.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: AppColors.dark),
              ),
            ),
        ],
      ),
    );
  }
}