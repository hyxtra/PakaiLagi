import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Pengaman keluar untuk tab utama Android; route di atasnya tetap normal.
class BackExitGuard extends StatefulWidget {
  const BackExitGuard({
    super.key,
    required this.child,
    required this.isHome,
    required this.goHome,
  });

  final Widget child;
  final bool isHome;
  final VoidCallback goHome;

  @override
  State<BackExitGuard> createState() => _BackExitGuardState();
}

class _BackExitGuardState extends State<BackExitGuard> {
  DateTime? _lastBack;
  static const _exitWindow = Duration(seconds: 2);

  @override
  void didUpdateWidget(covariant BackExitGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isHome != widget.isHome) _lastBack = null;
  }

  void _handleBack(bool didPop, Object? result) {
    if (didPop) return;
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      _lastBack = null;
      FocusManager.instance.primaryFocus?.unfocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
      return;
    }
    if (!widget.isHome) {
      _lastBack = null;
      widget.goHome();
      return;
    }
    final now = DateTime.now();
    final last = _lastBack;
    if (last != null && now.difference(last) <= _exitWindow) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
        content: Text('Tekan sekali lagi untuk keluar'),
        duration: _exitWindow,
        behavior: SnackBarBehavior.floating,
      ));
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return widget.child;
    }
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _handleBack,
      child: widget.child,
    );
  }
}
