import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran_memorization_engine/core/audio/hybrid_audio_player_service.dart';
import 'package:quran_memorization_engine/core/theme/app_theme.dart';
import 'package:quran_memorization_engine/data/datasources/local/database.dart';
import 'package:quran_memorization_engine/data/datasources/local/quran_text_data.dart';
import 'package:quran_memorization_engine/data/repositories/profile_repository_impl.dart';
import 'package:quran_memorization_engine/data/repositories/plan_repository_impl.dart';
import 'package:quran_memorization_engine/data/repositories/task_repository_impl.dart';
import 'package:quran_memorization_engine/data/repositories/mutashabihat_repository_impl.dart';
import 'package:quran_memorization_engine/presentation/blocs/profile/profile_bloc.dart';
import 'package:quran_memorization_engine/presentation/blocs/plan/plan_bloc.dart';
import 'package:quran_memorization_engine/presentation/blocs/plan/plan_event.dart';
import 'package:quran_memorization_engine/presentation/blocs/kids/kids_garden_cubit.dart';
import 'package:quran_memorization_engine/presentation/blocs/mutashabihat/mutashabihat_cubit.dart';
import 'package:quran_memorization_engine/presentation/blocs/audio/audio_cubit.dart';
import 'package:quran_memorization_engine/presentation/views/adult/adult_classical_home_view.dart';
import 'package:quran_memorization_engine/presentation/views/kids/kids_interactive_home_view.dart';
import 'package:quran_memorization_engine/presentation/views/adaptive_home_screen.dart';
import 'support/fake_audio_port.dart';
import 'package:quran_memorization_engine/core/constants/app_constants.dart';
import 'package:quran_memorization_engine/presentation/views/audio/riwayah_listening_card.dart';
import 'package:quran_memorization_engine/presentation/views/audio/audio_settings_sheet.dart';
import 'package:quran_memorization_engine/presentation/views/adult/widgets/quran_search_dialog.dart';
import 'package:quran_memorization_engine/presentation/views/adult/widgets/madani_mushaf_view_widget.dart';

class _Fixture {
  final db = AppDatabase.inMemory();
  final port = FakeAudioPort();
  late final service = HybridAudioPlayerService(
    backend: port,
    configureSession: false,
    sourceResolver: (_, __) async =>
        AudioSource.uri(Uri.parse('https://example.test/audio')),
  );
  late final audio = AudioCubit(audioService: service);
  late final profiles = ProfileBloc(
    profileRepository: ProfileRepositoryImpl(db: db),
  );
  late final plans = PlanBloc(
    planRepository: PlanRepositoryImpl(db: db),
    taskRepository: TaskRepositoryImpl(db: db),
  );
  late final garden = KidsGardenCubit(db: db);
  late final matches = MutashabihatCubit(
    repository: MutashabihatRepositoryImpl(db: db),
  );
  Widget host(Widget child, {double scale = 1}) =>
      RepositoryProvider<AppDatabase>.value(
        value: db,
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: profiles),
            BlocProvider.value(value: plans),
            BlocProvider.value(value: garden),
            BlocProvider.value(value: matches),
            BlocProvider.value(value: audio),
          ],
          child: MaterialApp(
            locale: const Locale('ar'),
            supportedLocales: const [Locale('ar')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.adultTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: RepaintBoundary(key: const ValueKey('capture'), child: child),
          ),
        ),
      );
  Future<void> close() async {
    await profiles.close();
    await plans.close();
    await garden.close();
    await matches.close();
    await audio.close();
    await service.dispose();
    await db.close();
  }
}

Future<void> _warm(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump();
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('capture')),
    );
    final rendered = await boundary.toImage(pixelRatio: 1);
    final bytes = await rendered.toByteData(format: ui.ImageByteFormat.png);
    final file = File('artifacts/ui/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    rendered.dispose();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    for (final family in <String, List<String>>{
      'Cairo': [
        'assets/fonts/Cairo-Regular.ttf',
        'assets/fonts/Cairo-Medium.ttf',
        'assets/fonts/Cairo-SemiBold.ttf',
        'assets/fonts/Cairo-Bold.ttf',
        'assets/fonts/Cairo-ExtraBold.ttf',
        'assets/fonts/Cairo-Black.ttf',
      ],
      'Amiri': [
        'assets/fonts/Amiri-Regular.ttf',
        'assets/fonts/Amiri-Bold.ttf',
      ],
      'NotoEmoji': ['assets/fonts/NotoEmoji.ttf'],
      'MaterialIcons': ['fonts/MaterialIcons-Regular.otf'],
    }.entries) {
      final loader = FontLoader(family.key);
      for (final asset in family.value) {
        loader.addFont(rootBundle.load(asset));
      }
      await loader.load();
    }
    await QuranTextData.initialize();
  });
  for (final size in [
    const Size(320, 640),
    const Size(360, 800),
    const Size(412, 900),
  ]) {
    testWidgets(
      'Adult layout ${size.width} and enlarged Arabic text have no overflows',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final f = _Fixture();
        f.plans.add(LoadPlanForUserEvent(f.db.profiles.first.userId));
        await tester.pumpWidget(
          f.host(const AdultClassicalHomeView(), scale: 1.4),
        );
        await _warm(tester);
        expect(tester.takeException(), isNull);
        if (size.width == 360) await _capture(tester, 'adult-360');
        for (var i = 0; i < 7; i++) {
          await tester.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -600),
          );
          await _warm(tester);
          expect(tester.takeException(), isNull);
        }
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(f.close);
      },
    );
  }
  testWidgets(
    'Reciter and all-surah dropdowns actually update audio and selection',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      f.plans.add(LoadPlanForUserEvent(f.db.profiles.first.userId));
      await tester.pumpWidget(f.host(const AdultClassicalHomeView()));
      await _warm(tester);
      final selector = find.byKey(const ValueKey('reciter-husary_murattal'));
      await tester.ensureVisible(selector);
      await tester.tap(selector);
      await _warm(tester);
      final reader = find.text(
        AppConstants.availableReciters
            .firstWhere((r) => r.id == 'abdulrasheed_soufi')
            .nameArabic,
      );
      await tester.scrollUntilVisible(
        reader,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(reader);
      await _warm(tester);
      expect(f.audio.state.reciter.id, 'abdulrasheed_soufi');
      final surahField = find.byKey(const ValueKey('surah-1'));
      await tester.ensureVisible(surahField);
      await tester.tap(surahField);
      await _warm(tester);
      final nas = find.text('114 · الناس · 6 آية');
      await tester.scrollUntilVisible(
        nas,
        600,
        scrollable: find.byType(Scrollable).last,
        maxScrolls: 100,
      );
      await tester.tap(nas);
      await _warm(tester);
      expect(find.byKey(const ValueKey('surah-114')), findsOneWidget);
      final play = find.byKey(const ValueKey('play-selection'));
      await tester.ensureVisible(play);
      await tester.tap(play);
      await _warm(tester);
      expect(f.audio.state.currentItem?.surahNumber, 114);
      expect(f.port.playCalls, greaterThan(0));
      final fullPage = find.text('كامل الصفحة');
      await tester.ensureVisible(fullPage);
      await tester.tap(fullPage);
      await _warm(tester);
      await tester.ensureVisible(play);
      await tester.tap(play);
      await _warm(tester);
      expect(f.audio.state.currentItem?.surahNumber, 112);
      expect(f.audio.state.totalAyahs, 15);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
  testWidgets(
    'Kids layout, garden and game have no overflow on narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      final child = f.db.profiles[1];
      await f.db.switchActiveProfile(child.userId);
      f.garden.bindProfile(child);
      f.plans.add(LoadPlanForUserEvent(child.userId));
      await tester.pumpWidget(
        f.host(const KidsInteractiveHomeView(), scale: 1.4),
      );
      await _warm(tester);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'kids-320');
      for (var i = 0; i < 4; i++) {
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -500),
        );
        await _warm(tester);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
  testWidgets(
    'Original Mushaf page maps taps across surahs and renders highlighted verses',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      int? tappedSurah, tappedAyah;
      await tester.pumpWidget(
        f.host(
          Scaffold(
            body: SingleChildScrollView(
              child: MadaniMushafViewWidget(
                pageNumber: 604,
                surahNumber: 112,
                fromAyah: 1,
                toAyah: 4,
                portions: QuranTextData.getPageSegments(604),
                activePlayingSurah: 113,
                activePlayingAyah: 3,
                onAyahTapped: (_) {},
                onVerseTapped: (s, a) {
                  tappedSurah = s;
                  tappedAyah = a;
                },
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      final svg = find.byKey(const ValueKey('original-mushaf-page-604'));
      expect(svg, findsOneWidget);
      final rect = tester.getRect(svg);
      // Tap the middle of a real verse region read from the page geometry, so
      // the test tracks the generated assets instead of a hard-coded point.
      final geometry =
          jsonDecode(File('assets/mushaf/604.json').readAsStringSync())
              as Map<String, dynamic>;
      final verse1141 = (geometry['rects'] as List)
          .cast<List>()
          .firstWhere((r) => r[0] == 114 && r[1] == 1);
      final scale = rect.width / (geometry['viewBox'][2] as num).toDouble();
      final center = Offset(
        ((verse1141[3] as num).toDouble() + (verse1141[5] as num).toDouble()) /
            2,
        ((verse1141[4] as num).toDouble() + (verse1141[6] as num).toDouble()) /
            2,
      );
      await tester.tapAt(rect.topLeft + center * scale);
      await tester.pump();
      expect(tappedSurah, 114);
      expect(tappedAyah, 1);
      expect(tester.takeException(), isNull);
      await _capture(tester, 'mushaf-360');
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
  testWidgets(
    'Riwayah menu selects and plays each restored reading, then returns to Hafs',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      f.plans.add(LoadPlanForUserEvent(f.db.profiles.first.userId));
      await tester.pumpWidget(f.host(const AdultClassicalHomeView()));
      await _warm(tester);
      for (final riwayah in AppConstants.availableRiwayat.where(
        (r) => r.id != 'hafs',
      )) {
        final picker = find.byKey(
          ValueKey('riwayah-${f.audio.state.reciter.riwayahId}'),
        );
        await tester.ensureVisible(picker);
        await tester.tap(picker);
        await _warm(tester);
        final option = find.text(riwayah.nameArabic).last;
        await tester.ensureVisible(option);
        await tester.tap(option);
        await _warm(tester);
        expect(f.audio.state.reciter.riwayahId, riwayah.id);
        expect(find.byType(RiwayahListeningCard), findsOneWidget);
        expect(find.byType(MadaniMushafViewWidget), findsNothing);
        final play = find.byKey(const ValueKey('play-selection'));
        await tester.ensureVisible(play);
        await tester.tap(play);
        await _warm(tester);
        expect(f.audio.state.currentItem?.isWholeSurah, isTrue);
        expect(f.audio.state.totalAyahs, 1);
        expect(f.audio.state.highlightedAyah, isNull);
        expect(tester.takeException(), isNull);
      }
      final back = find.text('العودة لحفظ الآيات · حفص');
      await tester.ensureVisible(back);
      await tester.tap(back);
      await _warm(tester);
      expect(f.audio.state.reciter.riwayahId, 'hafs');
      expect(find.byType(MadaniMushafViewWidget), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
  testWidgets('Audio settings filters readers by the selected riwayah', (
    tester,
  ) async {
    final f = _Fixture();
    await tester.pumpWidget(f.host(const Scaffold(body: AudioSettingsSheet())));
    await _warm(tester);
    await tester.tap(find.byKey(const ValueKey('settings-riwayah-hafs')));
    await _warm(tester);
    await tester.tap(find.text('ورش عن نافع').last);
    await _warm(tester);
    expect(f.audio.state.reciter.id, 'husary_warsh');
    final readers = tester.widget<DropdownButtonFormField<String>>(
      find.byKey(const ValueKey('husary_warsh')),
    );
    expect(readers.initialValue, 'husary_warsh');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(f.close);
  });
  testWidgets(
    'Existing Quran search remains available and opens a matching verse',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      f.plans.add(LoadPlanForUserEvent(f.db.profiles.first.userId));
      await tester.pumpWidget(
        f.host(const AdultClassicalHomeView(), scale: 1.4),
      );
      await _warm(tester);
      await tester.tap(find.byKey(const ValueKey('quran-search-button')));
      await _warm(tester);
      expect(find.byType(QuranSearchDialog), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'نزلنا الذكر');
      await _warm(tester);
      expect(find.text('عرض بالمصحف'), findsWidgets);
      await tester.ensureVisible(find.text('عرض بالمصحف').first);
      await tester.tap(find.text('عرض بالمصحف').first);
      await _warm(tester);
      expect(find.byType(QuranSearchDialog), findsNothing);
      expect(find.byKey(const ValueKey('surah-15')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
  for (final age in [14, 15]) {
    testWidgets(
      'Onboarding saves gender/avatar and routes age $age correctly',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final f = _Fixture();
        final intro = FakeAudioPort();
        await tester.pumpWidget(f.host(AdaptiveHomeScreen(introPlayer: intro)));
        await _warm(tester);
        expect(intro.playCalls, 1);
        if (age == 14) await _capture(tester, 'onboarding-360');
        await tester.enterText(
          find.byKey(const ValueKey('profile-name')),
          'مريم',
        );
        await tester.enterText(
          find.byKey(const ValueKey('profile-age')),
          '$age',
        );
        await tester.ensureVisible(find.text('أنثى'));
        await tester.tap(find.text('أنثى'));
        await _warm(tester);
        await tester.ensureVisible(find.text('🌸'));
        await tester.tap(find.text('🌸'));
        await _warm(tester);
        final save = find.byKey(const ValueKey('save-profile'));
        await tester.ensureVisible(save);
        await tester.tap(save);
        await _warm(tester);
        expect(f.profiles.state.activeProfile?.gender, 'female');
        expect(f.profiles.state.activeProfile?.avatarId, '🌸');
        expect(
          age < 15
              ? find.byType(KidsInteractiveHomeView)
              : find.byType(AdultClassicalHomeView),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(f.close);
      },
    );
  }

  testWidgets(
    'QuranSearchDialog renders results without overflow at 320px and 1.4x scale',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      await tester.pumpWidget(
        f.host(
          Scaffold(body: QuranSearchDialog(onSelectVerse: (_, __, ___) {})),
          scale: 1.4,
        ),
      );
      await _warm(tester);
      await tester.enterText(find.byType(TextField), 'الصمد');
      await _warm(tester);
      expect(find.byIcon(Icons.play_circle_outline), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );

  testWidgets(
    'RiwayahListeningCard starts full surah playback when currentItem is null',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final f = _Fixture();
      f.audio.setRepetitionSettings(
        reciter: AppConstants.availableReciters.firstWhere(
          (r) => r.id == 'kouchi_warsh',
        ),
      );
      expect(f.audio.state.currentItem, isNull);
      await tester.pumpWidget(
        f.host(const Scaffold(body: RiwayahListeningCard(surahNumber: 112))),
      );
      await _warm(tester);
      await tester.tap(find.text('تشغيل السورة'));
      await _warm(tester);
      expect(f.audio.state.currentItem?.surahNumber, 112);
      expect(f.audio.state.currentItem?.isWholeSurah, isTrue);
      expect(f.audio.state.currentItem?.ayahNumber, 0);
      expect(f.audio.state.isPlaying, isTrue);
      expect(f.port.playCalls, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(f.close);
    },
  );
}
