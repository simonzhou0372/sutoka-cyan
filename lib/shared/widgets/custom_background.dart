import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_appearance_provider.dart';

class CustomBackground extends ConsumerWidget {
  const CustomBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider);
    final hasBackground = appearance.backgroundImagePath != null &&
        appearance.backgroundImagePath!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF4F8FF),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasBackground)
            _BackgroundImage(
              imagePath: appearance.backgroundImagePath!,
              blurSigma: appearance.backgroundBlur,
              overlayColor: appearance.backgroundOverlayColor,
            ),
          if (!hasBackground)
            const _DefaultBackground(),
          child,
        ],
      ),
    );
  }
}

class _DefaultBackground extends StatelessWidget {
  const _DefaultBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF4F8FF),
            Color(0xFFE8F0FF),
            Color(0xFFF0F4FF),
          ],
        ),
      ),
    );
  }
}

class _BackgroundImage extends StatelessWidget {
  const _BackgroundImage({
    required this.imagePath,
    required this.blurSigma,
    required this.overlayColor,
  });

  final String imagePath;
  final double blurSigma;
  final Color overlayColor;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(
          File(imagePath),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: const Color(0xFFF4F8FF),
          ),
        ),
        if (blurSigma > 0)
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
            child: Container(color: Colors.transparent),
          ),
        if (overlayColor != Colors.transparent)
          Container(color: overlayColor),
      ],
    );
  }
}
