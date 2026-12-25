import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

class Hearts2HeartsButton extends StatefulWidget {
  final bool isFavorite;
  final VoidCallback onTap;

  const Hearts2HeartsButton({
    super.key,
    required this.isFavorite,
    required this.onTap,
  });

  @override
  State<Hearts2HeartsButton> createState() => _Hearts2HeartsButtonState();
}

class _Hearts2HeartsButtonState extends State<Hearts2HeartsButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 1.35), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.35, end: 1.0), weight: 50),
    ]).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    _controller.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Hati Pertama (Kiri Belakang - Aksen Biru Safir)
              Transform.translate(
                offset: const Offset(-5, -2),
                child: Icon(
                  widget.isFavorite ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                  size: 24,
                  color: widget.isFavorite
                      ? AppTheme.primaryBlue.withOpacity(0.85)
                      : Colors.white24,
                ),
              ),
              // Hati Kedua (Kanan Depan - Bertaut / Dual Hearts K-Pop Motif)
              Transform.translate(
                offset: const Offset(4, 3),
                child: Icon(
                  widget.isFavorite ? Icons.favorite_rounded : Icons.favorite_outline_rounded,
                  size: 24,
                  color: widget.isFavorite ? AppTheme.accentCyan : Colors.white60,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}