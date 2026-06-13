import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/app_settings_provider.dart';
import 'providers/card_provider.dart';
import 'providers/contact_provider.dart';
import 'providers/event_provider.dart';
import 'providers/nfc_order_provider.dart';
import 'repositories/auth_repository.dart';
import 'repositories/card_repository.dart';
import 'repositories/contact_repository.dart';
import 'repositories/nfc_order_repository.dart';
import 'screens/onboarding/onboarding_gate.dart';
import 'screens/public/public_card_screen.dart';
import 'services/ai_service.dart';
import 'services/auth_service.dart';
import 'services/event_media_service.dart';
import 'services/nfc_service.dart';
import 'services/notification_service.dart';
import 'services/ocr_service.dart';
import 'services/qr_service.dart';
import 'services/speech_service.dart';
import 'utils/app_theme.dart';

/// Root widget for the networking app.
class GoCardApp extends StatelessWidget {
  GoCardApp({
    super.key,
    ICardRepository? cardRepository,
    IAuthRepository? authRepository,
    IContactRepository? contactRepository,
    INfcOrderRepository? nfcOrderRepository,
    QrService? qrService,
    OcrService? ocrService,
    NfcService? nfcService,
    NotificationService? notificationService,
    AiService? aiService,
    SpeechService? speechService,
    EventMediaService? eventMediaService,
    this.publicCardToken,
  })  : _cardRepository = publicCardToken == null
            ? (cardRepository ?? _createCardRepository())
            : null,
        _authRepository = publicCardToken == null
            ? (authRepository ?? _createAuthRepository())
            : null,
        _contactRepository = publicCardToken == null
            ? (contactRepository ?? _createContactRepository())
            : null,
        _nfcOrderRepository = publicCardToken == null
            ? (nfcOrderRepository ?? _createNfcOrderRepository())
            : null,
        _qrService = qrService ?? QrService(),
        _ocrService =
            publicCardToken == null ? (ocrService ?? OcrService()) : null,
        _nfcService =
            publicCardToken == null ? (nfcService ?? NfcService()) : null,
        _notificationService = publicCardToken == null
            ? (notificationService ?? NotificationService())
            : null,
        _aiService =
            publicCardToken == null ? (aiService ?? AiService()) : null,
        _speechService =
            publicCardToken == null ? (speechService ?? SpeechService()) : null,
        _eventMediaService = publicCardToken == null
            ? (eventMediaService ?? EventMediaService())
            : null;

  final ICardRepository? _cardRepository;
  final IAuthRepository? _authRepository;
  final IContactRepository? _contactRepository;
  final INfcOrderRepository? _nfcOrderRepository;
  final QrService _qrService;
  final OcrService? _ocrService;
  final NfcService? _nfcService;
  final NotificationService? _notificationService;
  final AiService? _aiService;
  final SpeechService? _speechService;
  final EventMediaService? _eventMediaService;
  final String? publicCardToken;

  static ICardRepository _createCardRepository() {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseCardRepository();
    }
    return InMemoryCardRepository();
  }

  static IAuthRepository _createAuthRepository() {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseAuthRepository();
    }
    return InMemoryAuthRepository(AuthService());
  }

  static IContactRepository _createContactRepository() {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseContactRepository();
    }
    return InMemoryContactRepository();
  }

  static INfcOrderRepository _createNfcOrderRepository() {
    if (Firebase.apps.isNotEmpty) {
      return FirebaseNfcOrderRepository();
    }
    return InMemoryNfcOrderRepository();
  }

  @override
  Widget build(BuildContext context) {
    if (publicCardToken != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.light,
        home: PublicCardScreen(cardToken: publicCardToken!),
      );
    }

    return MultiProvider(
      providers: [
        Provider<ICardRepository>.value(value: _cardRepository!),
        Provider<IAuthRepository>.value(value: _authRepository!),
        Provider<IContactRepository>.value(value: _contactRepository!),
        Provider<INfcOrderRepository>.value(value: _nfcOrderRepository!),
        Provider<QrService>.value(value: _qrService),
        Provider<OcrService>.value(value: _ocrService!),
        Provider<NfcService>.value(value: _nfcService!),
        Provider<NotificationService>.value(value: _notificationService!),
        Provider<AiService>.value(value: _aiService!),
        Provider<SpeechService>.value(value: _speechService!),
        Provider<EventMediaService>.value(value: _eventMediaService!),
        ChangeNotifierProvider(create: (_) => AppSettingsProvider()),
        ChangeNotifierProvider(create: (_) => EventProvider()),
        ChangeNotifierProvider(
          create: (context) => AuthProvider(context.read<IAuthRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => CardProvider(context.read<ICardRepository>()),
        ),
        ChangeNotifierProvider(
          create: (context) => ContactProvider(
            contactRepository: context.read<IContactRepository>(),
            cardRepository: context.read<ICardRepository>(),
            qrService: context.read<QrService>(),
            notificationService: context.read<NotificationService>(),
            aiService: context.read<AiService>(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              NfcOrderProvider(context.read<INfcOrderRepository>()),
        ),
      ],
      child: Consumer<AppSettingsProvider>(
        builder: (context, settings, child) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            home: const OnboardingGate(),
          );
        },
      ),
    );
  }
}
