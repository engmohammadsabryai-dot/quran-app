import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:audio_service/audio_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/audio/hybrid_audio_player_service.dart';
import 'core/audio/quran_audio_handler.dart';
import 'core/network/dio_client.dart';
import 'core/theme/app_theme.dart';
import 'data/datasources/local/database.dart';
import 'data/datasources/local/mushaf_page_store.dart';
import 'data/datasources/local/quran_text_data.dart';
import 'data/repositories/mutashabihat_repository_impl.dart';
import 'data/repositories/parental_reward_repository_impl.dart';
import 'data/repositories/plan_repository_impl.dart';
import 'data/repositories/profile_repository_impl.dart';
import 'data/repositories/task_repository_impl.dart';
import 'presentation/blocs/audio/audio_cubit.dart';
import 'presentation/blocs/kids/kids_garden_cubit.dart';
import 'presentation/blocs/kids/kids_journey_cubit.dart';
import 'presentation/blocs/mutashabihat/mutashabihat_cubit.dart';
import 'presentation/blocs/plan/plan_bloc.dart';
import 'presentation/blocs/profile/profile_bloc.dart';
import 'presentation/blocs/profile/profile_event.dart';
import 'presentation/views/adaptive_home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  // 0. Initialize Full Uthmanic Quran Dataset (6,236 Verses)
  try {
    await QuranTextData.initialize();
    await MushafPageStore.instance.init();
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    AppDatabase.usePersistentInstance(
      p.join(directory.path, 'memorization.sqlite'),
    );
  } catch (error) {
    debugPrint('Startup failed: $error');
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: Text(
              'تعذر تحميل البيانات. أعد تشغيل التطبيق وتأكد من توفر مساحة تخزين.',
              textDirection: TextDirection.rtl,
            ),
          ),
        ),
      ),
    );
    return;
  }

  // 1. Core Services Setup
  final networkClient = NetworkClient();
  final database = AppDatabase.instance;

  // 2. Audio Engine Setup & Background Playback Handler
  final hybridAudioService = HybridAudioPlayerService(
    networkClient: networkClient,
  );
  unawaited(() async {
    try {
      final audioHandler = await AudioService.init(
        builder: () => QuranAudioHandler(hybridAudioService.player),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.quran.memorization.mushaf.audio',
          androidNotificationChannelName: 'تلاوة القرآن الكريم',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
        ),
      );
      hybridAudioService.attachAudioHandler(audioHandler);
    } catch (e) {
      debugPrint('⚠️ AudioService background handler notice: $e');
    }
  }());

  // 3. Repositories
  final profileRepository = ProfileRepositoryImpl(db: database);
  final planRepository = PlanRepositoryImpl(db: database);
  final taskRepository = TaskRepositoryImpl(db: database);
  final mutashabihatRepository = MutashabihatRepositoryImpl(db: database);
  final parentalRewardRepository = ParentalRewardRepositoryImpl(db: database);

  runApp(
    QuranAppRoot(
      profileRepository: profileRepository,
      planRepository: planRepository,
      taskRepository: taskRepository,
      mutashabihatRepository: mutashabihatRepository,
      parentalRewardRepository: parentalRewardRepository,
      audioService: hybridAudioService,
    ),
  );
}

class QuranAppRoot extends StatelessWidget {
  final ProfileRepositoryImpl profileRepository;
  final PlanRepositoryImpl planRepository;
  final TaskRepositoryImpl taskRepository;
  final MutashabihatRepositoryImpl mutashabihatRepository;
  final ParentalRewardRepositoryImpl parentalRewardRepository;
  final HybridAudioPlayerService audioService;

  const QuranAppRoot({
    super.key,
    required this.profileRepository,
    required this.planRepository,
    required this.taskRepository,
    required this.mutashabihatRepository,
    required this.parentalRewardRepository,
    required this.audioService,
  });

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<AppDatabase>.value(
      value: profileRepository.database,
      child: MultiBlocProvider(
        providers: [
          BlocProvider<ProfileBloc>(
            create: (_) =>
                ProfileBloc(profileRepository: profileRepository)
                  ..add(const LoadProfilesEvent()),
          ),
          BlocProvider<PlanBloc>(
            create: (_) => PlanBloc(
              planRepository: planRepository,
              taskRepository: taskRepository,
            ),
          ),
          BlocProvider<AudioCubit>(
            create: (_) => AudioCubit(audioService: audioService),
          ),
          BlocProvider<KidsGardenCubit>(
            create: (_) => KidsGardenCubit(db: profileRepository.database),
          ),
          BlocProvider<KidsJourneyCubit>(
            create: (_) => KidsJourneyCubit(),
          ),
          BlocProvider<MutashabihatCubit>(
            create: (_) =>
                MutashabihatCubit(repository: mutashabihatRepository),
          ),
        ],
        child: MaterialApp(
          title: 'مصحف الحفظ والورد',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.adultTheme(),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            // Force Right-to-Left Arabic directionality across the app, and keep
            // the system font scale inside the range the layouts are built for,
            // so a large device font cannot clip a button label.
            final media = MediaQuery.of(context);
            return Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: media.copyWith(
                  textScaler: media.textScaler.clamp(
                    minScaleFactor: 0.9,
                    maxScaleFactor: 1.2,
                  ),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: const AdaptiveHomeScreen(),
        ),
      ),
    );
  }
}
