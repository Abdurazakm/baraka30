import 'dart:async';
import 'package:intl/date_symbol_data_local.dart';

// Widget tests mount screens directly and skip the app's locale setup.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  await initializeDateFormatting();
  await testMain();
}
