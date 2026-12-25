import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/presentation/widgets/h2h_emblem.dart';

class AlphabetScrollbar extends StatefulWidget {
  final List<String> availableAlphabets;
  final bool isReversed;
  final Function(String letter) onLetterSelected;

  const AlphabetScrollbar({
    super.key,
    required this.availableAlphabets,
    this.isReversed = false,
    required this.onLetterSelected,
  });

  static const List<String> standardAlphabets = [
    '#', 'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I',
    'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S',
    'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  @override
  State<AlphabetScrollbar> createState() => _AlphabetScrollbarState();
}

class _AlphabetScrollbarState extends State<AlphabetScrollbar> {
  String? _activeLetter;
  bool _isDragging = false;

  List<String> get _currentAlphabets {
    if (widget.isReversed) {
      return AlphabetScrollbar.standardAlphabets.reversed.toList();
    }
    return AlphabetScrollbar.standardAlphabets;
  }

  void _handleTouch(double localY, double maxHeight) {
    final list = _currentAlphabets;
    final itemHeight = maxHeight / list.length;
    final index = (localY / itemHeight).floor().clamp(0, list.length - 1);
    final letter = list[index];

    if (_activeLetter != letter) {
      setState(() {
        _activeLetter = letter;
      });
      widget.onLetterSelected(letter);
    }
  }

  @override
  Widget build(BuildContext context) {
    final alphabetList = _currentAlphabets;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Stack(
          alignment: Alignment.centerRight,
          clipBehavior: Clip.none,
          children: [
            // 1. GELEMBUNG INDIKATOR EMBLEM ASLI HEARTS2HEARTS (S-2 EMBLEM)
            if (_isDragging && _activeLetter != null)
              Positioned(
                right: 36,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceDark.withValues(alpha: 0.95),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryBlue.withAlpha(120),
                        blurRadius: 16,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(54, 54),
                        painter: H2HEmblemPainter(
                          strokeColor: AppTheme.accentCyan,
                          strokeWidth: 2.5,
                          hasGlow: true,
                        ),
                      ),
                      Text(
                        _activeLetter!,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // 2. STRIP INDEKS HURUF
            GestureDetector(
              behavior: HitTestBehavior.translucent,
              onVerticalDragStart: (details) {
                setState(() => _isDragging = true);
                _handleTouch(details.localPosition.dy, constraints.maxHeight);
              },
              onVerticalDragUpdate: (details) {
                _handleTouch(details.localPosition.dy, constraints.maxHeight);
              },
              onVerticalDragEnd: (_) {
                setState(() {
                  _isDragging = false;
                  _activeLetter = null;
                });
              },
              onVerticalDragCancel: () {
                setState(() {
                  _isDragging = false;
                  _activeLetter = null;
                });
              },
              child: Container(
                width: 24,
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: alphabetList.map((char) {
                    final isAvailable = widget.availableAlphabets.contains(char);
                    final isActive = _activeLetter == char;

                    return Expanded(
                      child: InkWell(
                        onTap: () {
                          setState(() => _activeLetter = char);
                          widget.onLetterSelected(char);
                          Future.delayed(const Duration(milliseconds: 400), () {
                            if (mounted) setState(() => _activeLetter = null);
                          });
                        },
                        child: Center(
                          child: Text(
                            char,
                            style: TextStyle(
                              fontSize: isActive ? 12 : 9.5,
                              fontWeight: isActive || isAvailable ? FontWeight.bold : FontWeight.normal,
                              color: isActive
                                  ? AppTheme.accentCyan
                                  : (isAvailable ? Colors.white70 : Colors.white24),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}