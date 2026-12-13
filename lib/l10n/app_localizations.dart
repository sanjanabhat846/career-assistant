import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

/// Supported language metadata for Career Assistant.
class SupportedLanguage {
  final Locale locale;
  final String nativeName;
  final String englishName;

  const SupportedLanguage({
    required this.locale,
    required this.nativeName,
    required this.englishName,
  });
}

/// Application localization strings supporting English (`en`), Hindi (`hi`),
/// and Spanish (`es`).
class AppLocalizations {
  final Locale locale;

  const AppLocalizations(this.locale);

  static const List<SupportedLanguage> supportedLanguages = [
    SupportedLanguage(
      locale: Locale('en'),
      nativeName: 'English',
      englishName: 'English',
    ),
    SupportedLanguage(
      locale: Locale('hi'),
      nativeName: 'हिन्दी',
      englishName: 'Hindi',
    ),
    SupportedLanguage(
      locale: Locale('es'),
      nativeName: 'Español',
      englishName: 'Spanish',
    ),
  ];

  static List<Locale> get supportedLocales =>
      supportedLanguages.map((l) => l.locale).toList();

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const LocalizationsDelegate<MaterialLocalizations>
      fallbackMaterialDelegate = _FallbackMaterialLocalizationsDelegate();

  static const LocalizationsDelegate<WidgetsLocalizations>
      fallbackWidgetsDelegate = _FallbackWidgetsLocalizationsDelegate();

  static const LocalizationsDelegate<CupertinoLocalizations>
      fallbackCupertinoDelegate = _FallbackCupertinoLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('en'));
  }

  static const Map<String, Map<String, String>> _localizedValues = {
    'en': {
      'appTitle': 'Career Assistant',
      'navHome': 'Home',
      'navResumeAnalysis': 'Resume Analysis',
      'navCareer': 'Career',
      'navProfile': 'Profile',
      'navSettings': 'Settings',
      'welcomeBack': 'Welcome back',
      'analyzeResume': 'Analyze Resume',
      'aiResumeImprove': 'AI Resume Improve',
      'careerGrowthTools': 'Career Growth Tools',
      'recentAnalyses': 'Recent Analyses',
      'targetCompanies': 'Target Companies',
      'settingsTitle': 'Settings',
      'appearance': 'Appearance',
      'darkMode': 'Dark Mode',
      'darkModeSubtitle': 'Toggle between light and dark theme',
      'themeMode': 'Theme Mode',
      'light': 'Light',
      'dark': 'Dark',
      'system': 'System',
      'language': 'Language',
      'languageSubtitle': 'Choose display language across the app',
      'accessibility': 'Accessibility & Display',
      'textSize': 'Text Size',
      'textSmall': 'Standard',
      'textLarge': 'Large',
      'textExtraLarge': 'Extra Large',
      'reduceMotion': 'Reduce Motion',
      'reduceMotionSubtitle': 'Minimize animations and screen transitions',
      'account': 'Account',
      'signedInEmail': 'Signed-in Email',
      'signOut': 'Sign Out',
      'signOutConfirm': 'Are you sure you want to sign out?',
      'cancel': 'Cancel',
      'profileTitle': 'Profile',
      'personalDetails': 'Personal & Academic Details',
      'saveProfile': 'Save Profile',
      'profileUpdated': 'Profile updated successfully.',
      'pressBackAgain': 'Press back again to exit',
      'signIn': 'Sign In',
      'signUp': 'Sign Up',
      'forgotPassword': 'Forgot Password?',
    },
    'hi': {
      'appTitle': 'करियर असिस्टेंट',
      'navHome': 'होम',
      'navResumeAnalysis': 'रिज्यूमे विश्लेषण',
      'navCareer': 'करियर',
      'navProfile': 'प्रोफ़ाइल',
      'navSettings': 'सेटिंग्स',
      'welcomeBack': 'वापसी पर स्वागत है',
      'analyzeResume': 'रिज्यूमे विश्लेषण करें',
      'aiResumeImprove': 'AI रिज्यूमे सुधार',
      'careerGrowthTools': 'करियर विकास टूल्स',
      'recentAnalyses': 'हाल के विश्लेषण',
      'targetCompanies': 'लक्षित कंपनियाँ',
      'settingsTitle': 'सेटिंग्स',
      'appearance': 'दिखावट',
      'darkMode': 'डार्क मोड',
      'darkModeSubtitle': 'लाइट और डार्क थीम के बीच बदलें',
      'themeMode': 'थीम मोड',
      'light': 'लाइट',
      'dark': 'डार्क',
      'system': 'सिस्टम',
      'language': 'भाषा',
      'languageSubtitle': 'ऐप की प्रदर्शन भाषा चुनें',
      'accessibility': 'सुलभता और डिस्प्ले',
      'textSize': 'टेक्स्ट का आकार',
      'textSmall': 'सामान्य',
      'textLarge': 'बड़ा',
      'textExtraLarge': 'अतिरिक्त बड़ा',
      'reduceMotion': 'मोशन कम करें',
      'reduceMotionSubtitle': 'एनीमेशन और ट्रांज़िशन कम करें',
      'account': 'खाता',
      'signedInEmail': 'साइन-इन ईमेल',
      'signOut': 'साइन आउट',
      'signOutConfirm': 'क्या आप वाकई साइन आउट करना चाहते हैं?',
      'cancel': 'रद्द करें',
      'profileTitle': 'प्रोफ़ाइल',
      'personalDetails': 'व्यक्तिगत और शैक्षणिक विवरण',
      'saveProfile': 'प्रोफ़ाइल सहेजें',
      'profileUpdated': 'प्रोफ़ाइल सफलतापूर्वक सहेजी गई।',
      'pressBackAgain': 'बाहर निकलने के लिए फिर से बैक दबाएँ',
      'signIn': 'साइन इन',
      'signUp': 'साइन अप',
      'forgotPassword': 'पासवर्ड भूल गए?',
    },
    'es': {
      'appTitle': 'Asistente Profesional',
      'navHome': 'Inicio',
      'navResumeAnalysis': 'Análisis CV',
      'navCareer': 'Carrera',
      'navProfile': 'Perfil',
      'navSettings': 'Ajustes',
      'welcomeBack': 'Bienvenido de nuevo',
      'analyzeResume': 'Analizar CV',
      'aiResumeImprove': 'Mejorar CV con IA',
      'careerGrowthTools': 'Herramientas de Carrera',
      'recentAnalyses': 'Análisis Recientes',
      'targetCompanies': 'Empresas Objetivo',
      'settingsTitle': 'Ajustes',
      'appearance': 'Apariencia',
      'darkMode': 'Modo Oscuro',
      'darkModeSubtitle': 'Cambiar entre tema claro y oscuro',
      'themeMode': 'Modo de Tema',
      'light': 'Claro',
      'dark': 'Oscuro',
      'system': 'Sistema',
      'language': 'Idioma',
      'languageSubtitle': 'Elige el idioma de visualización',
      'accessibility': 'Accesibilidad y Pantalla',
      'textSize': 'Tamaño de Texto',
      'textSmall': 'Estándar',
      'textLarge': 'Grande',
      'textExtraLarge': 'Muy Grande',
      'reduceMotion': 'Reducir Movimiento',
      'reduceMotionSubtitle': 'Minimizar animaciones y transiciones',
      'account': 'Cuenta',
      'signedInEmail': 'Correo Conectado',
      'signOut': 'Cerrar Sesión',
      'signOutConfirm': '¿Seguro que deseas cerrar sesión?',
      'cancel': 'Cancelar',
      'profileTitle': 'Perfil',
      'personalDetails': 'Datos Personales y Académicos',
      'saveProfile': 'Guardar Perfil',
      'profileUpdated': 'Perfil actualizado correctamente.',
      'pressBackAgain': 'Pulsa atrás otra vez para salir',
      'signIn': 'Iniciar Sesión',
      'signUp': 'Registrarse',
      'forgotPassword': '¿Olvidaste tu contraseña?',
    },
  };

  String _get(String key) {
    final lang = _localizedValues[locale.languageCode] ?? _localizedValues['en']!;
    return lang[key] ?? _localizedValues['en']![key] ?? key;
  }

  String get appTitle => _get('appTitle');
  String get navHome => _get('navHome');
  String get navResumeAnalysis => _get('navResumeAnalysis');
  String get navCareer => _get('navCareer');
  String get navProfile => _get('navProfile');
  String get navSettings => _get('navSettings');
  String get welcomeBack => _get('welcomeBack');
  String get analyzeResume => _get('analyzeResume');
  String get aiResumeImprove => _get('aiResumeImprove');
  String get careerGrowthTools => _get('careerGrowthTools');
  String get recentAnalyses => _get('recentAnalyses');
  String get targetCompanies => _get('targetCompanies');
  String get settingsTitle => _get('settingsTitle');
  String get appearance => _get('appearance');
  String get darkMode => _get('darkMode');
  String get darkModeSubtitle => _get('darkModeSubtitle');
  String get themeMode => _get('themeMode');
  String get light => _get('light');
  String get dark => _get('dark');
  String get system => _get('system');
  String get language => _get('language');
  String get languageSubtitle => _get('languageSubtitle');
  String get accessibility => _get('accessibility');
  String get textSize => _get('textSize');
  String get textSmall => _get('textSmall');
  String get textLarge => _get('textLarge');
  String get textExtraLarge => _get('textExtraLarge');
  String get reduceMotion => _get('reduceMotion');
  String get reduceMotionSubtitle => _get('reduceMotionSubtitle');
  String get account => _get('account');
  String get signedInEmail => _get('signedInEmail');
  String get signOut => _get('signOut');
  String get signOutConfirm => _get('signOutConfirm');
  String get cancel => _get('cancel');
  String get profileTitle => _get('profileTitle');
  String get personalDetails => _get('personalDetails');
  String get saveProfile => _get('saveProfile');
  String get profileUpdated => _get('profileUpdated');
  String get pressBackAgain => _get('pressBackAgain');
  String get signIn => _get('signIn');
  String get signUp => _get('signUp');
  String get forgotPassword => _get('forgotPassword');
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

class _FallbackMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackMaterialLocalizationsDelegate old) => false;
}

class _FallbackWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _FallbackWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<WidgetsLocalizations> load(Locale locale) =>
      DefaultWidgetsLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackWidgetsLocalizationsDelegate old) => false;
}

class _FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => AppLocalizations.supportedLocales
      .any((l) => l.languageCode == locale.languageCode);

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.delegate.load(const Locale('en'));

  @override
  bool shouldReload(_FallbackCupertinoLocalizationsDelegate old) => false;
}
