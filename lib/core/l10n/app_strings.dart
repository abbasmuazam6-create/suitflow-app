import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Every user-facing string, in English and Urdu. Widgets never hold literal
/// text; they ask this class, so a language is added in one place.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const supportedLocales = [Locale('en'), Locale('ur')];
  static const delegate = _AppStringsDelegate();

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings) ??
        const AppStrings(Locale('en'));
  }

  bool get isUrdu => locale.languageCode == 'ur';

  /// Picks the English or Urdu text. Public so feature string files can use it.
  String tr(String en, String ur) => isUrdu ? ur : en;

  String _t(String en, String ur) => tr(en, ur);

  // General
  String get appName => 'SuitFlow';
  String get tagline => _t('From fabric to customer', 'کپڑے سے گاہک تک');
  String get retry => _t('Try again', 'دوبارہ کوشش کریں');
  String get genericError =>
      _t('Something went wrong.', 'کچھ غلط ہو گیا۔');
  String get switchLanguage => _t('اردو', 'English');
  String get comingSoon => _t('Coming soon', 'جلد آ رہا ہے');
  String get loading => _t('Loading', 'لوڈ ہو رہا ہے');

  // Sign in
  String get signInTitle => _t('Sign in', 'سائن اِن');
  String get loginLabel => _t('Email or phone', 'ای میل یا فون نمبر');
  String get passwordLabel => _t('Password', 'پاس ورڈ');
  String get signIn => _t('Sign in', 'سائن اِن کریں');
  String get welcomeBack => _t('Welcome back', 'خوش آمدید');
  String get signInHint => _t(
        'Sign in to manage your stock, sales and accounts.',
        'اپنا اسٹاک، فروخت اور حسابات سنبھالنے کے لیے سائن اِن کریں۔',
      );
  String get showPassword => _t('Show password', 'پاس ورڈ دکھائیں');
  String get hidePassword => _t('Hide password', 'پاس ورڈ چھپائیں');
  String get signOut => _t('Sign out', 'سائن آؤٹ');
  String get loginRequired =>
      _t('Enter your email or phone.', 'اپنی ای میل یا فون نمبر لکھیں۔');
  String get passwordRequired =>
      _t('Enter your password.', 'اپنا پاس ورڈ لکھیں۔');
  String get platformAdminUsesWeb => _t(
        'Platform administrators sign in on the web dashboard, not in the app.',
        'پلیٹ فارم ایڈمن ایپ میں نہیں، ویب ڈیش بورڈ پر سائن اِن کرتے ہیں۔',
      );

  // Home
  String welcome(String name) => _t('Welcome, $name', 'خوش آمدید، $name');
  String get noAccess => _t(
        'Nothing is available for your account yet. Ask your business admin.',
        'آپ کے اکاؤنٹ کے لیے ابھی کچھ دستیاب نہیں۔ اپنے بزنس ایڈمن سے رابطہ کریں۔',
      );

  // Sections
  String get purchases => _t('Purchases', 'خریداری');
  String get suppliers => _t('Suppliers', 'سپلائرز');
  String get inventory => _t('Inventory', 'اسٹاک');
  String get production => _t('Production', 'پروڈکشن');
  String get distribution => _t('Distribution', 'تقسیم');
  String get villages => _t('Villages', 'گاؤں');
  String get representatives => _t('Representatives', 'نمائندے');
  String get customers => _t('Customers', 'گاہک');
  String get sales => _t('Sales', 'فروخت');
  String get recoveries => _t('Recoveries', 'وصولیاں');
  String get accounts => _t('Accounts', 'اکاؤنٹس');
  String get commission => _t('Commission', 'کمیشن');
  String get reports => _t('Reports', 'رپورٹس');
  String get users => _t('Users', 'صارفین');
  String get settings => _t('Settings', 'سیٹنگز');
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) {
    return AppStrings.supportedLocales
        .any((supported) => supported.languageCode == locale.languageCode);
  }

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture(AppStrings(locale));

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
