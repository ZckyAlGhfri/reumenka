import 'package:flutter/material.dart';
import 'package:reumenka/core/theme/app_theme.dart';
import 'package:reumenka/data/repositories/stats_repository.dart';

Future<String?> showUserNameEditDialog(
  BuildContext context, {
  required String currentName,
}) async {
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => _UserProfileNameDialog(initialName: currentName),
  );

  if (result == null) return null;
  await StatsRepository.instance.setUserDisplayName(result);
  return result;
}

class _UserProfileNameDialog extends StatefulWidget {
  final String initialName;

  const _UserProfileNameDialog({required this.initialName});

  @override
  State<_UserProfileNameDialog> createState() => _UserProfileNameDialogState();
}

class _UserProfileNameDialogState extends State<_UserProfileNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasInitial = widget.initialName.trim().isNotEmpty;

    return AlertDialog(
      backgroundColor: AppTheme.surfaceDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: const Row(
        children: [
          Icon(Icons.person_outline_rounded, color: AppTheme.accentCyan),
          SizedBox(width: 10),
          Text(
            'Profil Pendengar',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Masukkan nama panggilanmu agar sapaan di Statistik dan Reumenka Stats terasa lebih personal. Boleh dikosongkan jika tidak ingin menampilkan nama.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 12.5,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: 24,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Contoh: Zcky',
              filled: true,
              fillColor: AppTheme.bgDark,
              counterStyle: const TextStyle(color: Colors.white54),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppTheme.accentCyan),
              ),
            ),
            onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
          ),
        ],
      ),
      actions: [
        if (hasInitial)
          TextButton(
            onPressed: () => Navigator.of(context).pop(''),
            child: const Text(
              'Hapus Nama',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.accentCyan,
            foregroundColor: AppTheme.bgDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            'Simpan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}
