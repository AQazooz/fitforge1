import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AppStrings {
  const AppStrings(this.isArabic);

  factory AppStrings.of(BuildContext context) {
    final code = Localizations.maybeLocaleOf(context)?.languageCode;
    if (code != null) return AppStrings(code == 'ar');
    return AppStrings(Directionality.of(context) == TextDirection.rtl);
  }

  final bool isArabic;

  String get toggleLanguageLabel => isArabic ? 'EN' : 'العربية';
  String get toggleLanguageTooltip =>
      isArabic ? 'Switch to English' : 'التبديل إلى العربية';

  // Auth
  String get loginHeroTitle => isArabic
      ? 'ابنِ قوتك.\nوتابع تقدمك.'
      : 'Build strength.\nTrack progress.';
  String get loginHeroSubtitle => isArabic
      ? 'التدريب والتغذية والقياسات الحيوية — في تجربة واحدة مركزة.'
      : 'Training, nutrition, and body insights — forged into one focused experience.';
  String get welcomeBack => isArabic ? 'مرحبًا بعودتك' : 'Welcome back';
  String get signInSubtitle => isArabic
      ? 'سجّل الدخول لمتابعة تدريبك.'
      : 'Sign in to continue your training.';
  String get emailLabel => isArabic ? 'البريد الإلكتروني' : 'Email';
  String get invalidEmail =>
      isArabic ? 'أدخل بريدًا إلكترونيًا صحيحًا' : 'Enter a valid email';
  String get passwordLabel => isArabic ? 'كلمة المرور' : 'Password';
  String get passwordTooShort => isArabic
      ? 'يجب أن تكون كلمة المرور 6 أحرف على الأقل'
      : 'Password must be at least 6 characters';
  String get signIn => isArabic ? 'تسجيل الدخول' : 'Sign in';
  String get createAnAccount =>
      isArabic ? 'إنشاء حساب جديد' : 'Create an account';
  String get demoPreview => isArabic ? 'معاينة التطبيق' : 'Demo preview';

  String get registerHeroTitle => isArabic
      ? 'أقوى نسخة منك\nتبدأ من هنا.'
      : 'Your strongest self\nstarts here.';
  String get registerHeroSubtitle => isArabic
      ? 'أنشئ ملفك الرياضي وحوّل كل تمرين إلى تقدم ملموس.'
      : 'Create your athlete profile and turn every workout into measurable progress.';
  String get createAccountTitle => isArabic ? 'إنشاء حساب' : 'Create account';
  String get createAccountSubtitle => isArabic
      ? 'ابدأ ببناء ملفك الشخصي في FitForge.'
      : 'Start building your FitForge profile.';
  String get confirmPasswordLabel =>
      isArabic ? 'تأكيد كلمة المرور' : 'Confirm password';
  String get passwordsDoNotMatch =>
      isArabic ? 'كلمتا المرور غير متطابقتين' : 'Passwords do not match';
  String get alreadyHaveAccount => isArabic
      ? 'لديك حساب بالفعل؟ سجّل الدخول'
      : 'Already have an account? Sign in';
  String get accountCreatedNotice => isArabic
      ? 'تم إنشاء الحساب. تحقق من بريدك الإلكتروني إذا كان التأكيد مفعّلًا.'
      : 'Account created. Check your email if confirmation is enabled.';

  String friendlyAuthError(Object error) {
    if (error is AuthException) {
      final msg = error.message.toLowerCase();
      if (msg.contains('invalid login credentials')) {
        return isArabic
            ? 'البريد الإلكتروني أو كلمة المرور غير صحيحة.'
            : 'Invalid email or password.';
      }
      if (msg.contains('email not confirmed')) {
        return isArabic
            ? 'يرجى تأكيد بريدك الإلكتروني قبل تسجيل الدخول.'
            : 'Please confirm your email before signing in.';
      }
      if (msg.contains('user already registered')) {
        return isArabic
            ? 'هذا البريد الإلكتروني مسجل مسبقًا.'
            : 'This email is already registered.';
      }
      return error.message;
    }
    if (error is StateError &&
        '$error'.contains('Supabase is not configured')) {
      return isArabic
          ? 'الاتصال بـ Supabase غير مهيأ في هذه النسخة.'
          : 'Supabase is not configured in this build.';
    }
    return isArabic
        ? 'تعذر إتمام الطلب، حاول مرة أخرى.'
        : 'Could not complete the request. Please try again.';
  }

  // Dashboard
  String get homeNav => isArabic ? 'الرئيسية' : 'Home';
  String get trainNav => isArabic ? 'التدريب' : 'Train';
  String get nutritionNav => isArabic ? 'التغذية' : 'Nutrition';
  String get progressNav => isArabic ? 'التقدم' : 'Progress';
  String get profileTooltip => isArabic ? 'الملف الشخصي' : 'Profile';
  String get settingsTooltip => isArabic ? 'الإعدادات' : 'Settings';
  String get moreTooltip => isArabic ? 'المزيد' : 'More';
  String get editProfile => isArabic ? 'تعديل الملف الشخصي' : 'Edit profile';
  String get bodyMetrics => isArabic ? 'القياسات الحيوية' : 'Body metrics';
  String get foodDatabase => isArabic ? 'قاعدة الأطعمة' : 'Food database';
  String get settings => isArabic ? 'الإعدادات' : 'Settings';
  String get signOut => isArabic ? 'تسجيل الخروج' : 'Sign out';
  String get tryAgain => isArabic ? 'إعادة المحاولة' : 'Try again';

  String heroGreeting(String? name) {
    final clean = name?.trim() ?? '';
    if (clean.isEmpty) {
      return isArabic ? 'مستعد للتمرين؟' : 'Ready to forge?';
    }
    return isArabic ? 'مستعد يا $clean؟' : 'Ready, $clean?';
  }

  String get heroSubtitle => isArabic
      ? 'قوتك القادمة تُبنى جلسة بعد جلسة.'
      : 'Your future strength is built one session at a time.';
  String get startWorkout => isArabic ? 'ابدأ التمرين' : 'Start workout';

  String goalBadge(String? goal) => switch (goal) {
    'muscle_gain' => isArabic ? 'بناء العضلات' : 'BUILD MUSCLE',
    'fat_loss' => isArabic ? 'خسارة الدهون' : 'LOSE FAT',
    'recomposition' => isArabic ? 'إعادة تشكيل الجسم' : 'RECOMPOSITION',
    'maintenance' => isArabic ? 'المحافظة' : 'MAINTAIN',
    'performance' => isArabic ? 'تحسين الأداء' : 'PERFORMANCE',
    _ => isArabic ? 'ابنِ أفضل نسخة منك' : 'BUILD YOUR BEST',
  };

  String get bodySnapshot => isArabic ? 'ملخص القياسات' : 'Body snapshot';
  String get bodySnapshotSubtitle =>
      isArabic ? 'آخر قياساتك المسجلة' : 'Your latest recorded metrics';
  String get noMeasurementsTitle =>
      isArabic ? 'لا توجد قياسات بعد' : 'No measurements yet';
  String get noMeasurementsSubtitle => isArabic
      ? 'أضف قياسك الأساسي لتبدأ متابعة التقدم.'
      : 'Add your baseline to start tracking progress.';
  String get addMeasurement => isArabic ? 'إضافة قياس' : 'Add measurement';
  String get weightLabel => isArabic ? 'الوزن' : 'Weight';
  String get bodyFatLabel => isArabic ? 'نسبة الدهون' : 'Body fat';
  String get muscleLabel => isArabic ? 'الكتلة العضلية' : 'Muscle';
  String get bmiLabel => isArabic ? 'مؤشر الكتلة' : 'BMI';

  String get quickAccess => isArabic ? 'الوصول السريع' : 'Quick access';
  String get quickAccessSubtitle =>
      isArabic ? 'كل ما تحتاجه اليوم' : 'Everything you need today';
  String get trainingPlanTitle => isArabic ? 'خطة التدريب' : 'Training plan';
  String get trainingPlanSubtitle =>
      isArabic ? 'افتح جلسة اليوم' : 'Open today’s session';
  String get nutritionSubtitle =>
      isArabic ? 'تتبّع السعرات والماكروز' : 'Track calories and macros';
  String get smartCoachTitle => isArabic ? 'المدرب الذكي' : 'Smart coach';
  String get smartCoachSubtitle =>
      isArabic ? 'احسب أهدافك اليومية' : 'Generate your daily targets';
  String get progressSubtitle =>
      isArabic ? 'راجع الأداء والسجل' : 'Review performance';
}
