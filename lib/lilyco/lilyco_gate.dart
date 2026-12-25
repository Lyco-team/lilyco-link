import 'dart:async';

import 'package:fl_clash/pages/home.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lilyco_auth_view.dart';
import 'lilyco_config.dart';
import 'lilyco_simple_home.dart';
import 'lilyco_state.dart';

class LilycoAppGate extends ConsumerStatefulWidget {
  const LilycoAppGate({super.key});

  @override
  ConsumerState<LilycoAppGate> createState() => _LilycoAppGateState();
}

class _LilycoAppGateState extends ConsumerState<LilycoAppGate> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(lilycoControllerProvider.notifier).hydrate());
  }

  @override
  Widget build(BuildContext context) {
    final hasViewSize = ref.watch(
      viewSizeProvider.select((size) => !size.isEmpty),
    );
    if (!hasViewSize) {
      return ColoredBox(color: SurfaceLevel.page.colorOf(context.colorScheme));
    }
    final state = ref.watch(lilycoControllerProvider);
    if (state.simpleMode) {
      return state.isLoggedIn
          ? const LilycoSimpleHome()
          : const LilycoAuthView();
    }
    final copy = LilycoCopy.of(context);
    return Stack(
      children: [
        const HomePage(),
        PositionedDirectional(
          end: 16,
          top: MediaQuery.paddingOf(context).top + 8,
          child: FilledButton.icon(
            onPressed: () {
              unawaited(
                ref.read(lilycoControllerProvider.notifier).setSimpleMode(true),
              );
            },
            icon: const GlyphIcon(AppGlyphs.bolt, size: 16, fill: 1),
            label: Text(copy.simpleModePill),
          ),
        ),
      ],
    );
  }
}
