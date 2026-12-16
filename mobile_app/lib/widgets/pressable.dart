import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Bouncy press effect: the child shrinks a little while pressed.
/// Put it around a Card/InkWell (the InkWell still handles the tap).
class Bouncy extends StatefulWidget {
  final Widget child;
  final double scale;
  final bool enabled;
  const Bouncy({super.key, required this.child, this.scale = 0.965, this.enabled = true});

  @override
  State<Bouncy> createState() => _BouncyState();
}

class _BouncyState extends State<Bouncy> {
  bool _down = false;
  Offset? _start;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (e) {
        _start = e.position;
        _set(true);
      },
      onPointerMove: (e) {
        if (_start != null && (e.position - _start!).distance > 10) _set(false); // scrolling, not pressing
      },
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 140),
        curve: _down ? Curves.easeOut : Curves.elasticOut,
        child: widget.child,
      ),
    );
  }
}

/// Staggered list entrance: fade + slide up, delayed by index.
extension StaggerX on Widget {
  Widget staggered(int index, {double offset = 0.08}) => animate(delay: (45 * (index > 10 ? 10 : index)).ms)
      .fadeIn(duration: 380.ms, curve: Curves.easeOut)
      .slideY(begin: offset, end: 0, duration: 380.ms, curve: Curves.easeOutCubic);
}
