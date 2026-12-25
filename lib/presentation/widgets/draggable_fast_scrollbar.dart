import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';

class DraggableFastScrollbar extends StatefulWidget {
  final ScrollController controller;

  const DraggableFastScrollbar({super.key, required this.controller});

  @override
  State<DraggableFastScrollbar> createState() => _DraggableFastScrollbarState();
}

class _DraggableFastScrollbarState extends State<DraggableFastScrollbar> {
  double _thumbPositionRatio = 0.0;
  bool _isDragging = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_updateThumbFromScroll);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_updateThumbFromScroll);
    super.dispose();
  }

  void _updateThumbFromScroll() {
    if (!widget.controller.hasClients || _isDragging) return;
    final maxScroll = widget.controller.position.maxScrollExtent;
    if (maxScroll > 0) {
      setState(() {
        _thumbPositionRatio = (widget.controller.offset / maxScroll).clamp(0.0, 1.0);
      });
    }
  }

  void _handleDrag(double localY, double trackHeight) {
    final clampedY = localY.clamp(0.0, trackHeight);
    final ratio = (clampedY / trackHeight).clamp(0.0, 1.0);

    setState(() {
      _thumbPositionRatio = ratio;
    });

    if (widget.controller.hasClients) {
      final maxScroll = widget.controller.position.maxScrollExtent;
      widget.controller.jumpTo(ratio * maxScroll);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final trackHeight = constraints.maxHeight - 40; // Kurangi tinggi thumb
        final topOffset = _thumbPositionRatio * trackHeight;

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragStart: (details) {
            setState(() => _isDragging = true);
            _handleDrag(details.localPosition.dy, trackHeight);
          },
          onVerticalDragUpdate: (details) {
            _handleDrag(details.localPosition.dy, trackHeight);
          },
          onVerticalDragEnd: (_) {
            setState(() => _isDragging = false);
          },
          child: Container(
            width: 36, // Area sentuh lega agar jempol mudah menangkap
            alignment: Alignment.topRight,
            child: Padding(
              padding: EdgeInsets.only(top: topOffset, right: 4),
              child: Container(
                width: 8,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppTheme.primaryBlue, AppTheme.accentCyan],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.primaryBlue.withAlpha(120),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}