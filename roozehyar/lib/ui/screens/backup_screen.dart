/// «پشتیبان‌گیری و بازیابی» — encrypted local `.roozehyarbackup` files.
/// Export writes to the app documents dir (share via OS when supported);
/// import reads listed files back. Password-protected AES-256 (spec §2, §10).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/store.dart';
import '../widgets/common.dart';
import '../widgets/local_files.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});
  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  final _expPass = TextEditingController();
  List<String> _files = [];

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    _files = await listBackupFiles();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _expPass.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    if (_expPass.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('رمز حداقل ۶ نویسه باشد.')));
      return;
    }
    final s = AppScope.of(context);
    final blob = BackupCodec.export(s.data, _expPass.text);
    final name =
        'roozehyar-backup-${DateTime.now().millisecondsSinceEpoch}.roozehyarbackup';
    final messenger = ScaffoldMessenger.of(context);
    final path = await saveLocalText(name, blob);
    await _refresh();
    messenger.showSnackBar(SnackBar(
        content: Text(path == null
            ? 'ذخیره ناموفق بود.'
            : 'فایل رمزنگاری‌شده ذخیره شد:\n$name')));
  }

  Future<void> _import(String name) async {
    final s = AppScope.of(context);
    final passController = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رمز فایل پشتیبان'),
        content: TextField(
            controller: passController,
            obscureText: true,
            autofocus: true,
            decoration: const InputDecoration(hintText: 'رمزی که هنگام گرفتن پشتیبان گذاشتی')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, passController.text),
              child: const Text('بازیابی')),
        ],
      ),
    );
    if (!mounted) return;
    if (password == null || password.isEmpty) return;
    final dir = await getApplicationDocumentsDirectory();
    final content = await File('${dir.path}/$name').readAsString();
    if (!mounted) return;
    final ok = await s.importFrom(content, password);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'اطلاعات با موفقیت بازیابی شد.'
            : 'رمز نادرست یا فایل خراب است.')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پشتیبان‌گیری و بازیابی')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Center(child: AppImage('backup_lock_phone', height: 140)),
          const SizedBox(height: 8),
          const Text(
              'فایل پشتیبان با AES-256 و رمز دلخواه خودت روی همین دستگاه '
              'ساخته می‌شود. می‌توانی بعداً روی گوشی دیگری بازگردانی.',
              style: TextStyle(fontSize: 13, height: 1.8)),
          const SizedBox(height: 14),
          const DecorDivider(label: 'پشتیبان جدید'),
          TextField(
            controller: _expPass,
            obscureText: true,
            decoration: const InputDecoration(
                labelText: 'رمز عبور پشتیبان', hintText: 'حداقل ۶ نویسه'),
          ),
          const SizedBox(height: 10),
          FilledButton(onPressed: _export, child: const Text('ساخت فایل پشتیبان')),
          const SizedBox(height: 18),
          const DecorDivider(label: 'فایل‌های موجود'),
          if (_files.isEmpty)
            const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                  child: Text('هنوز فایلی ساخته نشده.',
                      style: TextStyle(color: Colors.black45))),
            ),
          for (final f in _files)
            SoftCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: Text(f,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13)),
                trailing: TextButton(
                    onPressed: () => _import(f), child: const Text('بازیابی')),
              ),
            ),
          const SizedBox(height: 10),
          Text('مسیر: پوشه اسناد برنامه',
              style: TextStyle(
                  fontSize: 11, color: Theme.of(context).hintColor)),
        ],
      ),
    );
  }
}
