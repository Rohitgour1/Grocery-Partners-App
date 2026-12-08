import 'dart:ui' as ui;
import 'dart:ui';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' show BlocBuilder, BlocProvider;
import 'package:project/helper/services/analytics_service.dart';
import 'package:project/helper/services/crashlytics_service.dart';
import 'package:project/provider/policyAndTermsProvider.dart';
import 'package:project/provider/deliveryBoyStatusProvider.dart';
import 'package:project/provider/sellerStatusProvider.dart';
import 'package:project/provider/homeMainScreenProvider.dart';
import 'package:project/provider/productTranslationProvider.dart';
import 'package:project/repositories/productTranslationApi.dart';
import 'helper/utils/generalImports.dart';
late final SharedPreferences prefs;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  prefs = await SharedPreferences.getInstance();
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    await AnalyticsService.initialize();
    await CrashlyticsService.initialize();
    FlutterError.onError = (errorDetails) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails);
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  } catch (_) {}
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: ColorsRes.appColorTransparent,
      systemNavigationBarColor: ColorsRes.appColorTransparent,
      systemNavigationBarContrastEnforced: false,
    ),
  );
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<LanguageProvider>(
          create: (context) {
            return LanguageProvider();
          },
        ),
        ChangeNotifierProvider<ProductListProvider>(
          create: (context) {
            return ProductListProvider();
          },
        ),
        ChangeNotifierProvider<SettingsProvider>(
          create: (context) {
            return SettingsProvider();
          },
        ),
        ChangeNotifierProvider<SellerStatusProvider>(
          create: (context) {
            return SellerStatusProvider();
          },
        ),
        ChangeNotifierProvider<DeliveryBoyStatusProvider>(
          create: (context) {
            return DeliveryBoyStatusProvider();
          },
        ),
        ChangeNotifierProvider<CategoryListProvider>(
          create: (context) {
            return CategoryListProvider();
          },
        ),
        ChangeNotifierProvider<AttributeProvider>(
          create: (context) {
            return AttributeProvider();
          },
        ),
        ChangeNotifierProvider<ModuleProvider>(
          create: (context) {
            return ModuleProvider();
          },
        ),
        ChangeNotifierProvider<PolicyAndTermsProvider>(
          create: (context) {
            return PolicyAndTermsProvider();
          },
        ),
        ChangeNotifierProvider<HomeMainScreenProvider>(
          create: (context) {
            return HomeMainScreenProvider();
          },
        ),
        ChangeNotifierProvider<ProductTranslationProvider>(
          create: (context) {
            return ProductTranslationProvider(
              repository: ProductTranslationRepository(),
            );
          },
        ),
        ChangeNotifierProvider<LogoutProvider>(
          create: (context) {
            return LogoutProvider();
          },
        ),
      ],
      child: MyApp(),
    ),
  );
}
class MyApp extends StatefulWidget {
  const MyApp({Key? key}) : super(key: key);
  @override
  MyAppState createState() => MyAppState();
}
class GlobalScrollBehavior extends ScrollBehavior {
  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }
}
class MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
  }
  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<SessionManager>(
      create: (_) => SessionManager(prefs: prefs),
      child: Consumer<SessionManager>(
        builder: (context, SessionManager sessionNotifier, child) {
          Constant.session = Provider.of<SessionManager>(
            context,
            listen: false,
          );
          return BlocProvider<ThemeModeCubit>(
            create: (_) => ThemeModeCubit(),
            child: BlocBuilder<ThemeModeCubit, ThemeState>(
              builder: (context, themeState) {
                final ThemeModeCubit themeModeCubit = context
                    .read<ThemeModeCubit>();
                ui.PlatformDispatcher.instance.onPlatformBrightnessChanged =
                    () => themeModeCubit.onPlatformBrightnessChanged(
                      ui.PlatformDispatcher.instance.platformBrightness,
                    );
                return _buildApp(context, themeState);
              },
            ),
          );
        },
      ),
    );
  }
  Widget _buildApp(BuildContext context, ThemeState themeState) {
    return Consumer<LanguageProvider>(
      builder: (context, languageProvider, child) {
        Constant.session = Provider.of<SessionManager>(context);
        return
          MaterialApp(
          builder: (context, child) {
            return ScrollConfiguration(
              behavior: GlobalScrollBehavior(),
              child: Directionality(
                textDirection:
                    languageProvider.languageDirection.toLowerCase() == "rtl"
                    ? ui.TextDirection.rtl
                    : ui.TextDirection.ltr,
                child:
                Overlay(
                  initialEntries: [
                    OverlayEntry(
                      builder: (context) => SafeArea(
                        bottom: Platform.isAndroid ? true : false,
                        top: false,
                        child: child!,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          navigatorKey: Constant.navigatorKay,
          navigatorObservers: [
            if (AnalyticsService.observer != null) AnalyticsService.observer!,
          ],
          onGenerateRoute: RouteGenerator.generateRoute,
          initialRoute: "/",
          scrollBehavior: ScrollGlowBehavior(),
          debugShowCheckedModeBanner: false,
          title: Constant.appName,
          theme: ColorsRes.lightTheme.copyWith(
            textTheme: GoogleFonts.latoTextTheme(
              ThemeData(brightness: Brightness.light).textTheme,
            ),
          ),
          darkTheme: ColorsRes.darkTheme.copyWith(
            textTheme: GoogleFonts.latoTextTheme(
              ThemeData(brightness: Brightness.dark).textTheme,
            ),
          ),
          themeMode: themeState.themeMode,
          home: SplashScreen(),
        );
      },
    );
  }
}