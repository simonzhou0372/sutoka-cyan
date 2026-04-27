import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/router/app_router.dart';
import '../core/theme/app_appearance_provider.dart';
import '../features/source/services/js_render/inappwebview_js_render_engine.dart';

class SutokaApp extends ConsumerWidget {
  const SutokaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final appearance = ref.watch(appearanceProvider);

    return InAppWebViewJsRenderWidget(
      child: MaterialApp.router(
        title: 'Sutoka Cyan',
        debugShowCheckedModeBanner: false,
        theme: appearance.toThemeData(),
        routerConfig: router,
      ),
    );
  }
}
