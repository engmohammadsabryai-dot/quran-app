import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:uuid/uuid.dart';

import '../../../data/datasources/local/database.dart';
import '../../../data/datasources/secure/secure_storage_service.dart';
import '../../../domain/models/parental_reward.dart';

Future<bool> unlockParentalGate(
  BuildContext context, {
  SecureStorageService? storage,
}) async {
  final secure = storage ?? SecureStorageService();
  bool hasPin;
  try {
    hasPin = await secure.getParentalPin() != null;
    if (!hasPin) {
      final approved = await const MethodChannel('quran_app/parent_device_auth')
          .invokeMethod<bool>('confirmDeviceCredential');
      if (approved != true) return false;
      hasPin = await secure.getParentalPin() != null;
    }
  } on Exception {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('فعّل قفل شاشة الجهاز لتعيين رمز ولي الأمر.'),
        ),
      );
    }
    return false;
  }
  if (!context.mounted) return false;
  return await showDialog<bool>(
        context: context,
        builder: (_) => _PinDialog(storage: secure, setup: !hasPin),
      ) ??
      false;
}

class _PinDialog extends StatefulWidget {
  final SecureStorageService storage;
  final bool setup;
  const _PinDialog({required this.storage, required this.setup});
  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pin = TextEditingController(), _confirm = TextEditingController();
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _pin.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (_busy) return;
    if (!RegExp(r'^\d{4,8}$').hasMatch(_pin.text) ||
        (widget.setup && _pin.text != _confirm.text)) {
      setState(() => _error = 'أدخل من 4 إلى 8 أرقام وتأكد من تطابق التأكيد.');
      return;
    }
    setState(() => _busy = true);
    try {
      if (widget.setup) await widget.storage.saveParentalPin(_pin.text);
      final valid = await widget.storage.verifyParentalPin(_pin.text);
      if (!mounted) return;
      if (valid) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _busy = false;
          _error = 'الرمز غير صحيح أو مقفل مؤقتًا. بعد 5 محاولات خاطئة انتظر 5 دقائق.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'تعذر الوصول للتخزين الآمن. حاول مرة أخرى.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.setup ? 'إعداد رمز ولي الأمر' : 'بوابة ولي الأمر'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.setup
                ? 'على ولي الأمر اختيار الرمز وحفظه بعيدًا عن الطفل.'
                : 'أدخل الرمز لإدارة المكافآت أو استلامها.',
          ),
          TextField(
            key: const ValueKey('parent-pin'),
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            maxLength: 8,
            decoration: const InputDecoration(labelText: 'الرمز'),
          ),
          if (widget.setup)
            TextField(
              controller: _confirm,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 8,
              decoration: const InputDecoration(labelText: 'تأكيد الرمز'),
            ),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: _busy ? null : _verify,
        child: const Text('تأكيد'),
      ),
    ],
  );
}

Future<void> showRewardEditor(
  BuildContext context,
  String userId, {
  AppDatabase? database,
}) async {
  if (!await unlockParentalGate(context) || !context.mounted) return;
  final db = database ?? AppDatabase.instance;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _RewardEditor(userId: userId, db: db),
  );
}

class _RewardEditor extends StatefulWidget {
  final String userId;
  final AppDatabase db;
  const _RewardEditor({required this.userId, required this.db});
  @override
  State<_RewardEditor> createState() => _RewardEditorState();
}

class _RewardEditorState extends State<_RewardEditor> {
  String? _saveError;
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController(),
      _description = TextEditingController();
  final _quarters = TextEditingController(text: '1'),
      _streak = TextEditingController(text: '0');
  bool _busy = false;
  @override
  void dispose() {
    for (final c in [_title, _description, _quarters, _streak]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.db.upsertReward(
        ParentalReward(
          rewardId: const Uuid().v4(),
          userId: widget.userId,
          title: _title.text.trim(),
          description: _description.text.trim(),
          targetQuarterMilestone: int.parse(_quarters.text),
          targetStreakMilestone: int.parse(_streak.text),
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _saveError = 'تعذر حفظ المكافأة. حاول مرة أخرى.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('مكافأة لطفلك'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_saveError != null)
              Text(_saveError!, style: const TextStyle(color: Colors.red)),
            TextFormField(
              controller: _title,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'المكافأة · نزهة أو لعبة مثلًا',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'اكتب المكافأة' : null,
            ),
            TextFormField(
              controller: _description,
              maxLength: 240,
              decoration: const InputDecoration(labelText: 'تفاصيل الاتفاق'),
            ),
            TextFormField(
              controller: _quarters,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'عدد الأرباع · يمكن 0',
              ),
              validator: (v) =>
                  int.tryParse(v ?? '') == null ||
                      int.parse(v!) < 0 ||
                      int.parse(v) > 240
                  ? 'أدخل عددًا من 0 إلى 240'
                  : null,
            ),
            TextFormField(
              controller: _streak,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'أيام التتابع · يمكن 0',
              ),
              validator: (v) =>
                  int.tryParse(v ?? '') == null ||
                      int.parse(v!) < 0 ||
                      int.parse(v) > 365
                  ? 'أدخل عددًا من 0 إلى 365'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: const Text('حفظ المكافأة'),
      ),
    ],
  );
}
