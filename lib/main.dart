
import 'dart:async';
import 'dart:io' show Platform;

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:iwaymaps/websocket/UserLog.dart';
import 'package:iwaymaps/websocket/interactionManager.dart';
import 'package:iwaymaps/websocket/navigationLogManager.dart';
import 'package:iwaymaps/websocket/sessionManager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '/localization/locales.dart';
import 'AiimsJammu/Screens/DoctorProfile1.dart';
import 'AiimsJammu/Screens/ServiceInfo1.dart';
import 'AiimsJammu/Screens/guest_entry.dart';
import 'API/guest_signup.dart';
import 'DATABASE/openAppBoxes.dart';
import 'config.dart';
import 'Elements/deeplinks.dart';
import 'MainScreen.dart';
import 'service/map_calling_function.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;


final interactionManager = InteractionManager();
final sessionManager = SessionManager();
final navigationManager=NavigationLogManager();

/// Root navigator, so deep links can open screens from outside the widget tree.
final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // await Firebase.initializeApp();
  await FlutterLocalization.instance.ensureInitialized();
  var directory = await getApplicationDocumentsDirectory();
  Hive.init(directory.path);
  await openAppBoxes();
  await interactionManager.initialize();
  await sessionManager.initialize();
  await navigationManager.initialize();
  // await Firebase.initializeApp();

  var switchDatabaseBox = Hive.box('SwitchingDatabaseInfo');
  if(!switchDatabaseBox.containsKey("greenDataBase")){
    switchDatabaseBox.put('greenDataBase', true);
  }else{
    print("greenDataBase contians key");
  }
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);


  WakelockPlus.enable();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver{
  late String googleSignInUserName='';
  final FlutterLocalization localization = FlutterLocalization.instance;
  StreamSubscription<Uri>? _linkSubscription;
  String? _accessToken;
  String? initialDocId;
  String? initialServiceId;
  bool isLocating=false;
  bool _migratingExistingUser = false;
  late final Future<bool> _startupSessionFuture;
  late io.Socket _socket;
  wsocket soc = wsocket("com.iwayplus.aiimsjammu");

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SessionManager().startSession();
    configureLocalization();
    // _initializeSocket();
    //  LocationTrackingService().initialize();
    // LocationTrackingService().startTracking();

    // One subscription for the app's lifetime. app_links also delivers the
    // link that cold-started the app on this stream.
    _linkSubscription = AppLinks().uriLinkStream.listen(_onDeepLink);

    _startupSessionFuture = _restoreSession();
    _migrateExistingUser();

  }

  Future<bool> _restoreSession() async {
    if (Hive.box('SignInDatabase').get('accessToken') != null) return true;
    return GuestSignup.signInExistingGuest();
  }

  Future<void> _migrateExistingUser() async {
    if (_migratingExistingUser) return;
    _migratingExistingUser = true;
    try {
      await GuestSignup.migrateExistingSession();
    } catch (error) {
      // The existing session remains available; retry when the app resumes.
      debugPrint('Guest migration failed: $error');
    } finally {
      _migratingExistingUser = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }


  void _onDeepLink(Uri uri) {
    // A cold-start link can arrive before the navigator exists.
    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onDeepLink(uri));
      return;
    }
    if (NavigationService.openFromDeepLink(navContext, uri)) return;
    Deeplink.deeplinkConditions(uri, navContext).then((_) {
      if (!mounted) return;
      setState(() {
        initialDocId = Deeplink.initialDocId;
        initialServiceId = Deeplink.initialServiceId;
        _accessToken = Deeplink.accessToken;
      });
    });
  }

  void configureLocalization(){
    localization.init(mapLocales: LOCALES, initLanguageCode: 'en');
    localization.onTranslatedLanguage = ontranslatedLanguage;
  }


  void _initializeSocket() {
    _socket = io.io(AppConfig.baseUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true, // Automatically connects on app start
      'reconnection': true, // Enables auto-reconnect
      'reconnectionAttempts': 5, // Tries reconnecting 5 times
      'reconnectionDelay': 2000, // 2s delay between retries
    });

    _socket.onConnect((_) async {
      print('✅ Connected to WebSocket Server in main.dart');
      // sendMessage();
    });

    _socket.onDisconnect((_) => print('⚠️ Disconnected from WebSocket Server main.dart'));
    _socket.onError((data) => print('❌ WebSocket Error main.dart : $data'));
    _socket.onReconnect((_) => print('🔄 Reconnecting...'));

     }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused) {
      // App went to background
      print("App is in the background");
      InteractionManager().syncLogsToServer("");
      SessionManager().endSession();
      NavigationLogManager().syncLogsToServer();
    } else if (state == AppLifecycleState.resumed) {
      // App came to foreground
      print("App is in the foreground");
      _migrateExistingUser();
    }
  }

  void ontranslatedLanguage(Locale? locale){
    setState(() {

    });
  }
  Widget _mainScreen() => MainScreen(
    key: ValueKey(Hive.box('SignInDatabase').get('isGuest') == true),
    initialIndex: 0,
  );
  @override
  Widget build(BuildContext context) {
    bool isIOS = Platform.isIOS;
    bool isAndroid = Platform.isAndroid;
    if(isIOS){
      print("IOS");
    }else if(isAndroid){
      print("Android");
    }
    return
      MaterialApp(
      navigatorKey: rootNavigatorKey,
      title: "IWAYPLUS",
      theme: ThemeData(
        primarySwatch: Colors.blue,
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: Color(0xff0B6B94), // Change cursor color
          selectionColor: Colors.greenAccent.withOpacity(0.5), // Change selection color
          selectionHandleColor: Color(0xff0B6B94), // Change selection handle color
        ),
      ),
      home: FutureBuilder<bool>(
        future: _startupSessionFuture,
        builder: (BuildContext context, AsyncSnapshot<bool> snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return Scaffold(
              backgroundColor: Colors.white,
              body: Center(child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/images/signinlogo.png', width: 88),
                  const SizedBox(height: 14),
                  const Text('AIIMS JAMMU NAVIGATION',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 22),
                  const CircularProgressIndicator(),
                ],
              )),
            );
          }
          if (snapshot.data != true) return const GuestEntry();

          if (initialDocId != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.pushNamed(context, '/doctor/$initialDocId');
            });
          } else if (initialServiceId != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              Navigator.pushNamed(context, '/service/$initialServiceId');
            });
          }
          return _mainScreen();
        },
      ),
      supportedLocales: [
        Locale('en'), // English
        Locale('hi'), // Hindi
        // Locale('es'), // Spanish
        // Locale('fr'), // French
        // Locale('de'), // German
        Locale('ta'), // Tamil
        Locale('te'), // Telugu
        Locale('pa'), // Punjabi
      ],
      localizationsDelegates: localization.localizationsDelegates,
      onGenerateRoute: (settings) {
        if (settings.name!.startsWith('/doctor/')) {
          final docId = settings.name!.substring('/doctor/'.length);
          return MaterialPageRoute(
            builder: (context) => DoctorProfile1(docId: docId),
          );
        } else if (settings.name!.startsWith('/service/')) {
          final serviceId = settings.name!.substring('/service/'.length);
          return MaterialPageRoute(
            builder: (context) => ServiceInfo1(id: serviceId),
          );
        }
        return null;
      },
      //LoginScreen(),
      // MainScreen(initialIndex: 0,),

    );
  }
}
