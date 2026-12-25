import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

class ReumenkaNavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const ReumenkaNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

class ReumenkaCurvedNavBar extends StatefulWidget {
  final int currentIndex;
  final List<ReumenkaNavItem> items;
  final ValueChanged<int> onTap;

  const ReumenkaCurvedNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  static const double barHeight = 62.0;
  static const double crestProtrusion = 20.0;
  static const double totalVisualHeight = barHeight + crestProtrusion;

  @override
  State<ReumenkaCurvedNavBar> createState() => _ReumenkaCurvedNavBarState();
}

class _ReumenkaCurvedNavBarState extends State<ReumenkaCurvedNavBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _positionAnim;
  double _fromIndex = 0;
  double _toIndex = 0;

  @override
  void initState() {
    super.initState();
    _fromIndex = widget.currentIndex.toDouble();
    _toIndex = widget.currentIndex.toDouble();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _positionAnim = Tween<double>(begin: _fromIndex, end: _toIndex).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
  }

  @override
  void didUpdateWidget(covariant ReumenkaCurvedNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _fromIndex = _positionAnim.value;
      _toIndex = widget.currentIndex.toDouble();
      _positionAnim = Tween<double>(begin: _fromIndex, end: _toIndex).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, bottomPadding > 0 ? bottomPadding + 4 : 10),
      child: SizedBox(
        height: ReumenkaCurvedNavBar.totalVisualHeight,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final totalWidth = constraints.maxWidth;
            final tabWidth = totalWidth / widget.items.length;

            return AnimatedBuilder(
              animation: _positionAnim,
              builder: (context, _) {
                final animatedIndex = _positionAnim.value.clamp(0.0, (widget.items.length - 1).toDouble());
                final centerX = (animatedIndex + 0.5) * tabWidth;
                final activeItem = widget.items[widget.currentIndex];

                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. LATAR BAR KAPSUL MELENGKUNG DENGAN KUBAH MENGIKUTI TAB AKTIF
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CurvedNotchBarPainter(
                          centerX: centerX,
                          barTop: ReumenkaCurvedNavBar.crestProtrusion,
                        ),
                      ),
                    ),

                    // 2. BOLA IKON AKTIF BERGRADIEN BIRU-CYAN YANG MELUNCUR HALUS
                    Positioned(
                      left: centerX - 24,
                      top: 4,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [AppTheme.primaryBlue, AppTheme.accentCyan],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.primaryBlue.withAlpha(140),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 260),
                          switchInCurve: Curves.easeOutBack,
                          transitionBuilder: (child, anim) => ScaleTransition(
                            scale: Tween<double>(begin: 0.80, end: 1.0).animate(anim),
                            child: FadeTransition(opacity: anim, child: child),
                          ),
                          child: Icon(
                            activeItem.activeIcon,
                            key: ValueKey(widget.currentIndex),
                            color: Colors.black,
                            size: 24,
                          ),
                        ),
                      ),
                    ),

                    // 3. ITEM TAB INTERAKTIF (IKON NON-AKTIF + LABEL)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: ReumenkaCurvedNavBar.crestProtrusion,
                      bottom: 0,
                      child: Row(
                        children: List.generate(widget.items.length, (i) {
                          final item = widget.items[i];
                          final isSelected = i == widget.currentIndex;

                          return Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => widget.onTap(i),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    height: 28,
                                    child: AnimatedOpacity(
                                      opacity: isSelected ? 0.0 : 1.0,
                                      duration: const Duration(milliseconds: 160),
                                      child: AnimatedSlide(
                                        offset: isSelected ? const Offset(0, -0.35) : Offset.zero,
                                        duration: const Duration(milliseconds: 220),
                                        curve: Curves.easeOutCubic,
                                        child: Icon(
                                          item.icon,
                                          size: 22,
                                          color: Colors.white54,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: AnimatedDefaultTextStyle(
                                        duration: const Duration(milliseconds: 200),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                          color: isSelected ? AppTheme.accentCyan : Colors.white54,
                                        ),
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _CurvedNotchBarPainter extends CustomPainter {
  final double centerX;
  final double barTop;

  _CurvedNotchBarPainter({
    required this.centerX,
    required this.barTop,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const cornerR = 22.0;
    const notchHalf = 36.0;
    const crestTop = 0.0;

    final leftJoin = centerX - notchHalf;
    final rightJoin = centerX + notchHalf;

    final path = Path();

    // Mulai dari sisi kiri bawah sudut
    path.moveTo(0, h - cornerR);
    path.quadraticBezierTo(0, h, cornerR, h);
    path.lineTo(w - cornerR, h);
    path.quadraticBezierTo(w, h, w, h - cornerR);

    // Sisi kanan naik ke atas
    path.lineTo(w, barTop + cornerR);

    if (rightJoin > w - cornerR) {
      // Kubah berada di tab paling kanan: melengkung mulus dari sudut kanan ke puncak kubah
      path.cubicTo(
        w,
        barTop + 4,
        centerX + 24,
        crestTop,
        centerX,
        crestTop,
      );
    } else {
      path.quadraticBezierTo(w, barTop, w - cornerR, barTop);
      path.lineTo(rightJoin, barTop);
      path.cubicTo(
        rightJoin - 16,
        barTop,
        centerX + 22,
        crestTop,
        centerX,
        crestTop,
      );
    }

    if (leftJoin < cornerR) {
      // Kubah berada di tab paling kiri: melengkung mulus dari puncak kubah ke sudut kiri
      path.cubicTo(
        centerX - 24,
        crestTop,
        0,
        barTop + 4,
        0,
        barTop + cornerR,
      );
    } else {
      path.cubicTo(
        centerX - 22,
        crestTop,
        leftJoin + 16,
        barTop,
        leftJoin,
        barTop,
      );
      path.lineTo(cornerR, barTop);
      path.quadraticBezierTo(0, barTop, 0, barTop + cornerR);
    }

    path.close();

    // Bayangan lembut di belakang bar
    canvas.drawShadow(path, Colors.black.withValues(alpha: 0.75), 14, true);

    final fillPaint = Paint()
      ..color = AppTheme.surfaceDark
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFF28324A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CurvedNotchBarPainter oldDelegate) {
    return oldDelegate.centerX != centerX || oldDelegate.barTop != barTop;
  }
}
