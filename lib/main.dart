import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:numriddle/app.dart';
import 'package:numriddle/core/constants/app_env.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await dotenv.load(fileName: '.env', isOptional: true);
  if (kDebugMode) {
    final apiBaseUrlPresent =
        dotenv.isInitialized && dotenv.env.containsKey('API_BASE_URL');
    debugPrint(
      '[CONFIG] dotenv initialized: ${dotenv.isInitialized}; '
      'API_BASE_URL present: $apiBaseUrlPresent; '
      'non-empty: ${AppEnv.apiBaseUrl.isNotEmpty}',
    );
  }
  runApp(const ProviderScope(child: NumRiddleApp()));
}
