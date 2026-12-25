import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/song_repository.dart';

class SongSortModal extends StatefulWidget {
  final SongSortCriteria selectedCriteria;
  final bool isAscending;
  final Function(SongSortCriteria criteria, bool ascending) onApply;

  const SongSortModal({
    super.key,
    required this.selectedCriteria,
    required this.isAscending,
    required this.onApply,
  });

  @override
  State<SongSortModal> createState() => _SongSortModalState();
}

class _SongSortModalState extends State<SongSortModal> {
  late SongSortCriteria _criteria;
  late bool _ascending;

  @override
  void initState() {
    super.initState();
    _criteria = widget.selectedCriteria;
    _ascending = widget.isAscending;
  }

  String _getOrderLabel() {
    return switch (_criteria) {
      SongSortCriteria.title ||
      SongSortCriteria.artist ||
      SongSortCriteria.album =>
        _ascending ? 'A ke Z' : 'Z ke A',
      SongSortCriteria.dateAdded =>
        _ascending ? 'Terlama ke Terbaru' : 'Terbaru ke Terlama',
      SongSortCriteria.duration =>
        _ascending ? 'Terpendek ke Terpanjang' : 'Terpanjang ke Terpendek',
    };
  }

  void _toggleOrder() {
    setState(() {
      _ascending = !_ascending;
    });
    widget.onApply(_criteria, _ascending);
  }

  void _selectCriteria(SongSortCriteria newCriteria) {
    setState(() {
      _criteria = newCriteria;
    });
    widget.onApply(_criteria, _ascending);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Urutkan Lagu',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                TextButton.icon(
                  onPressed: _toggleOrder,
                  icon: Icon(
                    _ascending ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                    color: AppTheme.accentCyan,
                    size: 18,
                  ),
                  label: Text(
                    _getOrderLabel(),
                    style: const TextStyle(color: AppTheme.accentCyan, fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SongSortCriteria.values.map((criteria) {
                final isSelected = criteria == _criteria;

                return ChoiceChip(
                  label: Text(criteria.label),
                  selected: isSelected,
                  selectedColor: AppTheme.primaryBlue,
                  backgroundColor: AppTheme.surfaceLightDark,
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.white70,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                  side: BorderSide(
                    color: isSelected ? AppTheme.accentCyan : Colors.white12,
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  onSelected: (_) => _selectCriteria(criteria),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}