import 'package:flutter/material.dart';

Future<void> showPrivacyNotice(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: const Text('الخصوصية والبيانات'),
    content: const SingleChildScrollView(
      child: Text(
        'الملف الشخصي محلي على هذا الجهاز، وليس حسابًا عبر الإنترنت. '
        'يحفظ التطبيق الاسم الذي تختاره والعمر والأيقونة والإعدادات والتقدّم والمكافآت محليًا. '
        'عند بث التلاوة أو تنزيلها، يتصل الجهاز بمزوّد الصوت ويصل للمزوّد عنوان الاتصال وطلب الملف، '
        'ولا يرسل التطبيق بيانات الملف الشخصي ضمن طلب التلاوة.\n\n'
        'لحذف ملف محلي وتقدّمه، افتح الملفات الشخصية واضغط زر الحذف. '
        'لإزالة جميع بيانات التطبيق والتنزيلات والرمز، استخدم مسح بيانات التطبيق في إعدادات Android.',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('إغلاق'),
      ),
    ],
  ),
);
