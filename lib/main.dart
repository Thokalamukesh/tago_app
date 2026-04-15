import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'services/notification_service.dart';
import 'services/qr_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'dart:ui',
        context: ErrorDescription('while dispatching a platform error'),
      ),
    );
    return false;
  };

  final publicCardToken = _extractPublicCardToken();
  NotificationService? notificationService;

  try {
    if (publicCardToken == null) {
      notificationService = await _initializeAppDependencies();
    } else {
      await _initializeFirebase();
    }
  } catch (error, stackTrace) {
    debugPrint('Startup initialization failed: $error');
    debugPrintStack(stackTrace: stackTrace);
  }

  runApp(
    GoCardApp(
      notificationService: notificationService,
      publicCardToken: publicCardToken,
    ),
  );
}

Future<NotificationService> _initializeAppDependencies() async {
  await _initializeFirebase();
  final notificationService = NotificationService();
  await notificationService.initialize();
  return notificationService;
}

Future<void> _initializeFirebase() async {
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    FirebaseFirestore.instance.settings =
        const Settings(persistenceEnabled: true);
    debugPrint('Firebase Connected');
  } on FirebaseException catch (error, stackTrace) {
    debugPrint('Firebase initialization failed: ${error.message}');
    debugPrintStack(stackTrace: stackTrace);
    rethrow;
  } catch (error, stackTrace) {
    debugPrint('Unexpected Firebase setup error: $error');
    debugPrintStack(stackTrace: stackTrace);
    rethrow;
  }
}

String? _extractPublicCardToken() {
  if (!kIsWeb) {
    return null;
  }
  return QrService().extractPublicCardTokenFromUrl(Uri.base.toString());
}
