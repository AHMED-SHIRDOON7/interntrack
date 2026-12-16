import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../config.dart';
import '../theme/app_theme.dart';

/// ONE splash screen: animated logo + name + thin loading bar (~1 s).
/// Tapping anywhere skips immediately. No onboarding slides.
class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({super.key, required this.onDone});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const _duration = Duration(milliseconds: 1100);
  Timer? _timer;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(_duration, _finish);
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _timer?.cancel();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: Scaffold(
        body: Container(
          width: double.infinity,
          decoration: const BoxDecoration(gradient: AppColors.brandGradient),
          child: SafeArea(
            child: Column(
              children: [
                const Spacer(flex: 3),
                Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 12))],
                  ),
                  child: const Icon(Icons.work_history_rounded, size: 54, color: AppColors.primary),
                )
                    .animate()
                    .scale(begin: const Offset(0.4, 0.4), duration: 650.ms, curve: Curves.elasticOut)
                    .fadeIn(duration: 300.ms)
                    .then()
                    .shimmer(duration: 700.ms, color: AppColors.secondary.withValues(alpha: 0.35)),
                const SizedBox(height: 24),
                const Text(
                  AppConfig.appName,
                  style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                ).animate().fadeIn(delay: 200.ms, duration: 400.ms).slideY(begin: 0.4, curve: Curves.easeOutCubic),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    AppConfig.appTagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13.5),
                  ),
                ).animate().fadeIn(delay: 350.ms, duration: 400.ms),
                const SizedBox(height: 28),
                // thin loading bar (~1 s)
                SizedBox(
                  width: 140,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: _duration,
                      builder: (_, v, __) => LinearProgressIndicator(
                        value: v,
                        minHeight: 3,
                        color: AppColors.secondary,
                        backgroundColor: Colors.white.withValues(alpha: 0.25),
                      ),
                    ),
                  ),
                ),
                const Spacer(flex: 3),
                Text(
                  'Tap to continue',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.5),
                ).animate(onPlay: (c) => c.repeat(reverse: true)).fade(begin: 0.4, end: 1, duration: 900.ms),
                const SizedBox(height: 8),
                Text(
                  AppConfig.agencyName,
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 11.5),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
