import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/notification_service.dart';

/// Only a visible reader should suppress reminders. IndexedStack keeps the
/// Quran tab mounted even when the user switches to a different tab.
mixin ReaderFocus<T extends StatefulWidget> on State<T> {
  static final _readers = <Object>{};
  bool get readingActive => true;
  bool _top = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _top = ModalRoute.isCurrentOf(context) ?? true;
    _update(_top && readingActive);
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _update(_top && readingActive);
  }

  void _update(bool visible) {
    if (!NotificationService.supportsDhikr) return;
    final previous = _readers.isNotEmpty;
    if (visible) {
      _readers.add(this);
    } else {
      _readers.remove(this);
    }
    if (previous != _readers.isNotEmpty) _notify(_readers.isNotEmpty);
  }

  static Future<void> _notify(bool value) async {
    try {
      await NotificationService.dhikrChannel.invokeMethod<void>(
        'reading',
        value,
      );
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }

  @override
  void dispose() {
    _update(false);
    super.dispose();
  }
}
