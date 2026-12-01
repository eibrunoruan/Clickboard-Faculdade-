import 'package:clickboard/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide User;

import 'src/features/authentication/controllers/authentication_controller.dart';
import 'src/core/config/app_mode.dart';
import 'src/features/dashboard/repository/demo_notice_data.dart';
import 'src/features/dashboard/repository/notice_repository.dart';
import 'src/models/student_model.dart';
import 'src/providers/supabase_storage_service.dart';
import 'src/providers/token_supabase.dart';
import 'src/providers/utils_providers.dart';
import '/route_generator.dart';
import 'src/core/utils/theme/theme.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (firebaseEnabled) {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
  }
  if (!isDemoMode) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
      // manda o token do Firebase pro Supabase saber quem e o usuario (RLS)
      accessToken:
          firebaseEnabled ? () => tokenDoUsuario(FirebaseAuth.instance) : null,
    );
  }
  if (firebaseEnabled) {
    await FirebaseMessagingApi().initNotifications();
  }

  if (isDemoMode) {
    final container = ProviderContainer(overrides: [
      noticeRepositoryProvider.overrideWithValue(createDemoNoticeRepository()),
    ]);
    container.read(myUserProvider.notifier).update(
          Student(
            name: 'Coordenação de demonstração',
            roll: 'N/A',
            reg: '',
            email: 'demo@catolicasc.edu.br',
            dept: 'DEMO',
            session: 'DEMO',
            isAdmin: true,
            uid: 'demo-coordination',
          ),
        );
    runApp(UncontrolledProviderScope(
      container: container,
      child: const MyApp(),
    ));
    return;
  }

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends ConsumerStatefulWidget {
  const MyApp({super.key});

  @override
  ConsumerState<ConsumerStatefulWidget> createState() => _MyAppState();
}

class _MyAppState extends ConsumerState<MyApp> {
  Future<void> getData(User data) async {
    Student userModel = await ref
        .watch(authControllerProvider.notifier)
        .getUserData(data.uid)
        .first;
    ref.read(myUserProvider.notifier).update(userModel);
    ref.read(myPhotoProvider.notifier).update(data.photoURL);
  }

  @override
  Widget build(BuildContext context) {
    if (firebaseEnabled) {
      FirebaseAuth.instance.authStateChanges().listen((event) {
        if (event != null) {
          getData(event).then((value) {
            ref.read(myGoRouterProvider).refresh();
          });
        }
      });
    }

    return MaterialApp.router(
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark,
      routerConfig: ref.watch(myGoRouterProvider),
    );
  }
}
