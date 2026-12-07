# تجهيز أول إصدار لـGoogle Play

## بناء من نسخة نظيفة

المعرّف `com.engmohammadsabry.quran` يطابق ملفات APK التجريبية 1.2.0. رقم البناء 2008 أعلى من 2007 (آخر نسخة arm64 معلنة)، وtargetSdkVersion هو 36. لا تغيّر المعرّف إذا ظهر أن سجل Play Console أُنشئ بالفعل بمعرّف آخر؛ راجع السجل أولًا. مستخدمو النسخ المبنية بمعرّف `com.quran.memorization.mushaf` لا ينتقل تقدمهم تلقائيًا بين معرّفي الحزمة.

```bash
python -m pip install -r tools/requirements-mushaf.txt
python tools/prepare_mushaf.py
python tools/prepare_audio.py
flutter pub get
flutter analyze
flutter test
ORG_GRADLE_PROJECT_allowUnsignedRelease=true flutter build appbundle --release
```

آخر أمر للتدقيق فقط. الملف غير الموقّع لا يُرفع للمتجر. لبناء نسخة نشر استخدم مفتاح رفع جديد لدى مالك الحساب، وفعّل Play App Signing ليُنشئ Google مفتاح توزيع منفصلًا. اضبط `android/key.properties` محليًا ثم شغّل `flutter build appbundle --release` بدون خيار الحزمة غير الموقّعة. لا ترفع مفتاحًا أو كلمة مرور أو ملف إعدادات إلى Git أو إلى الدردشة. إن كان مفتاح قديم مستخدمًا في مكان آخر، عالجه كمفتاح مكشوف وبدّله حيثما استُخدم. تنظيف Git لا يلغي ضرورة تبديل المفتاح، وإعادة كتابة التاريخ تحتاج قرار مالك المستودع.

## قبل الرفع أو النشر

- اطلب بريد دعم عامًا من مالك التطبيق. راجع سياسة الخصوصية وقدّمها في صفحة عامة ثابتة، واملأ Data safety (مع تدقيق حركة شبكة إصدار المتجر)، والفئات العمرية وتناسب Families، وتقييم المحتوى. هذه ملفات محلية وليست حسابات على خادم.
- صرّح باستخدام `mediaPlayback` في Play Console وقدّم فيديو يوضح بدء التلاوة واستمرارها في الخلفية وإيقافها.
- أثبت حقوق التسجيلات المضمّنة والبث/التخزين من كل مزوّد. مولّد الصفحات يستخدم Mushaf Database المثبّت بالإصدار ويلحق إشعار ترخيصه؛ لا يفترض ترخيص المصدر المختلف المذكور في APK سابق. وثّق حقك في كل تسجيل أو استبعد غير المثبت.
- راجع دقة توقيتات العزاوي بالاستماع، ووضّح أن بعض آيات نوح لا تتوفر بصوته؛ لا تبدّل القارئ أو التوقيت بصمت.
- افحص ملف AAB الموقّع في Play Console وجرّب النسخة المستلمة من المسار الداخلي: تشغيل أوفلاين، التنزيل، إعادة فتح التطبيق، الأطفال، التبديل والحذف، قفل الشاشة والسماعات والمكالمات. استخدم هاتفًا حقيقيًا واختبر Android 16 / 16 KB.
- إن كان حساب المطوّر شخصيًا وأُنشئ بعد 13 نوفمبر 2023، راجع متطلب الاختبار المغلق 12/14 قبل طلب صلاحية الإنتاج.

المراجع: [Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756)، [الخصوصية وData safety](https://support.google.com/googleplay/android-developer/answer/10787469)، [Families](https://support.google.com/googleplay/android-developer/answer/9893335)، [الخدمة الأمامية](https://support.google.com/googleplay/android-developer/answer/13392821)، [16 KB](https://developer.android.com/guide/practices/page-sizes).
