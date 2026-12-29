# FitForge by ForgeLabs — Project Audit Report

تاريخ التدقيق: 2026-12-29
المستودع المرجعي: `AQazooz/fitforge` (`main` @ `109f8664edaed73486b0d002105f22c8989a598d`)
المستودع المستهدف: `AQazooz/fitforge1` (مستعاد محليًا على فرع `chore/restore-fitforge`)

---

## 1. ملخص الوضع قبل وبعد الاستعادة والإصلاح

### الوضع قبل الإصلاح (`AQazooz/fitforge` @ `main` `109f866`)
- **فشل Web Preview (Run #16)**: `flutter build web --release` كان يفشل فورًا بسبب عدم وجود مجلد `web/` في المستودع (`This project is not configured for the web`), وبسبب تثبيت `.github/workflows/flutter_web.yml` على `flutter-version: '3.35.0'` بينما `flutter_ci.yml` و`flutter_release.yml` على `3.47.2`، بالإضافة إلى تعطل `router.dart` إذا كانت أسرار Supabase فارغة.
- **عطل تشغيل التطبيق (Startup Crash)**: `lib/main.dart` كان يستدعي `runApp(const FitForgeApp())` بدون `ProviderScope` مع أن `FitForgeApp` من نوع `ConsumerWidget`.
- **فروع ومراجعات معلّقة (Open PRs)**: وجود 4 Pull Requests مفتوحة غير مدمجة في `fitforge`:
  - PR #2 (`feature/profile-workout-progress-nutrition`): إضافة `ProfilePage` وتحقق المدخلات وإبراز التمارين، لكنها متفرعة من نسخة قديمة تحذف تحديثات `0001_fitforge_schema.sql` و`0005`.
  - PR #4 (`codex/fitforge-design-system`), PR #5 (`codex/fitforge-design-phase-2`), PR #6 (`codex/fitforge-phase-2-integration`): أضافت نظام التصميم `FitForgeTheme` و`FitForgePage`، وإصلاح `ProviderScope`، ومجلد `web/`، ووضع العرض الآمن `FITFORGE_DEMO_MODE`، ودعم العربية/RTL، وهجرة الأمان `0006_workout_log_plan_ownership.sql`، و5 ملفات اختبار جديدة.
- **`AQazooz/fitforge1`**: كان فارغًا بالكامل (`size: 0`, بدون فروع).

### الوضع بعد الاستعادة والإصلاح (`chore/restore-fitforge`)
- استعادة التاريخ الكامل لـ Git من `AQazooz/fitforge` مع دمج تكامل المرحلة الثانية (`96307f4`) وإصلاح العيوب الحرجة المتبقية.
- توفير مجلد `web/` وإصلاح `flutter_web.yml` و`flutter_ci.yml` ليعمل البناء على Flutter `3.47.2` (Dart `3.13.2`).
- معالجة أخطاء الانهيار عند غياب تهيئة Supabase، وإصلاح زر تحديد الأهداف اليومية في شاشة التغذية، وتوحيد قيم `meal_type`، وضبط تنسيق جميع الملفات عبر `dart format`.

---

## 2. مصفوفة التدقيق الشاملة

### Architecture (المعمارية الحالية)
- **النمط**: Feature-First مبسط (`lib/app/`, `lib/core/`, `lib/features/<feature>/data|presentation/`).
- **إدارة الحالة**: `flutter_riverpod` (`^3.4.2`، مُثبّت فعليًا `3.5.0`). بعض الشاشات (`BiometricsPage`, `NutritionPage`, `ProgressPage`, `FoodSearchPage`, `NutritionCoachPage`) ما زالت تعتمد على `StatefulWidget` + `FutureBuilder` وتنشئ المستودعات مباشرة من `Supabase.instance.client` بدل حقنها عبر Riverpod Providers.
- **التنقل**: `go_router` (`^17.5.0`) مع `appRedirect` لحماية المسارات والتحقق من المصادقة واكتمال الملف الشخصي. جزء من تدفق التمارين (`WorkoutPlanPage`, `WorkoutDayPage`, `WorkoutSessionPage`) ما زال يستخدم `Navigator.push` / `Navigator.popUntil` داخل صفحات GoRouter.
- **نظام التصميم**: `FitForgeTheme.dark` و`FitForgeColors` في `lib/app/fitforge_theme.dart`، ومكونات التجاوب `FitForgePage` و`FitForgeSectionTitle` في `lib/app/responsive.dart`.

### Dependencies (المكتبات وإصداراتها في `pubspec.yaml`)
- **SDK**: Dart `>=3.9.0 <4.0.0`، Flutter `>=3.35.0` (بيئة الاختبار الفعلية: Flutter `3.47.2`, Dart `3.13.2`).
- **dependencies**:
  - `flutter` (SDK)
  - `flutter_localizations` (SDK — أُضيفت في تكامل المرحلة 2)
  - `cupertino_icons: ^1.0.8`
  - `flutter_riverpod: ^3.4.2`
  - `go_router: ^17.5.0`
  - `supabase_flutter: ^2.17.2`
- **dev_dependencies**:
  - `flutter_test` (SDK)
  - `flutter_lints: ^6.0.0`

### Implemented (المميزات المنفذة فعليًا)
- **Authentication**: تسجيل الدخول وإنشاء الحساب وتسجيل الخروج عبر `AuthRepository` و`AuthController` مع واجهة `AuthShell`.
- **Profile (الأساسي)**: إعداد الملف الشخصي وتعديله (`ProfileSetupPage` + مسار `/profile` و`/profile-setup`) وحفظه في `users_profiles`.
- **Biometrics (الأساسي)**: عرض سجل القياسات وإضافة قياس جديد (الوزن، نسبة الدهون، الكتلة العضلية، الخصر، وحساب BMI تلقائيًا من طول الملف الشخصي).
- **Dashboard**: شاشة رئيسية (`HomePage`) تعرض آخر القياسات الحيوية وإجراءات سريعة وقائمة تنقل سفلية على الشاشات الضيقة.
- **Workouts (الأساسي)**: إنشاء خطة البداية عبر RPC `create_starter_workout_plan`، استعراض الخطط والأيام والتمارين، بدء جلسة تمرين وتسجيل الجولات وإكمال الجلسة.
- **Progress (الأساسي)**: حساب ملخص الجلسات والجولات والحجم التدريبي وأفضل 1RM تقديري (`ProgressSummary`) وعرض سجل الجلسات.
- **Nutrition (الأساسي)**: عرض السعرات والماكروز اليومية، التنقل بين الأيام، إضافة وحذف الوجبات، تحديد الأهداف اليومية، البحث في `food_catalog`، وحاسبة التوصيات `NutritionIntelligence` (Katch-McArdle / Mifflin-St Jeor / Fallback).
- **Demo Mode**: وضع معاينة آمن للويب (`FITFORGE_DEMO_MODE=true`) يعرض تجربة عربية/إنجليزية بدون الحاجة لأسرار Supabase.

### Partial (المميزات المنفذة جزئيًا)
- **Profile**: لا يدعم تحويل وحدات الطول عند اختيار `imperial`، ولا يدعم خيار `prefer_not_to_say` الموجود في قاعدة البيانات، ولا يملك رفع/عرض الصورة الشخصية (`avatar_url`) رغم وجود العمود في الجدول.
- **Workout**: يدعم خطة البداية فقط؛ لا يمكن إنشاء خطة مخصصة، ولا إضافة/تعديل/حذف الأيام أو التمارين، ولا يوجد مؤقت راحة (Rest Timer) فعلي أثناء التمرين، ولا تعديل/حذف الجلسات.
- **Progress**: `ProgressRepository.getExerciseProgress` موجودة في المستودع لكنها غير معروضة في واجهة `ProgressPage`، ولا توجد رسوم بيانية أو ربط لقياسات الجسم (`athlete_biometrics`) مع التقدم التدريبي.
- **Nutrition**: لا يدعم تعديل الوجبات المسجلة، ولا يعرض تقدم الألياف (`fiber`) في البطاقة اليومية، ولا يتيح اختيار `meal_type` عند الإضافة من `FoodSearchPage`.
- **Localization & RTL**: تم ضبط `locale: Locale('ar')` في `FitForgeApp`، لكن غالبية الشاشات الفعلية (`HomePage`, `LoginPage`, `WorkoutsPage`, `NutritionPage`, `ProgressPage`, `ProfileSetupPage`) ما زالت نصوصها بالإنجليزية بينما الترجمة العربية موجودة فقط في `DemoPreviewPage` ورسالة خطأ `router.dart`.

### Missing (المميزات غير الموجودة)
- شاشة `Settings` مستقلة وإعدادات تبديل اللغة (العربية/الإنجليزية).
- إنشاء وإدارة البرامج التدريبية المخصصة ومكتبة التمارين في الواجهة.
- مؤقت راحة تفاعلي أثناء الجلسة النشطة.
- رسوم بيانية تاريخية للوزن والقياسات والحجم التدريبي.
- تعديل الوجبات المسجلة ودعم الألياف في الملخص اليومي.
- اختبارات تكامل شاملة مع Supabase أو اختبارات واجهة للميزات الأساسية (Profile/Workout/Nutrition CRUD).

### Bugs (الأخطاء المكتشفة)
1. **[تم الإصلاح في `codex/fitforge-phase-2-integration`]** `lib/main.dart` على `main` كان يفتقد `ProviderScope`.
2. **[تم الإصلاح في `codex/fitforge-phase-2-integration`]** `ProgressRepository.getExerciseProgress` على `main` كان يرتب بناءً على عمود `created_at` غير موجود في `workout_log_sets`.
3. **[تم الإصلاح في `codex/fitforge-phase-2-integration`]** غياب مجلد `web/` وإصدار Flutter قديم (`3.35.0`) في `flutter_web.yml` على `main`.
4. **[مُصلح في هذا الفرع]** `lib/app/router.dart`: استخدام `SupabaseConfig.client!` داخل `profileRepositoryProvider` يؤدي لانهيار التطبيق إذا كانت `SUPABASE_URL` / `SUPABASE_PUBLISHABLE_KEY` غير مهيأة.
5. **[مُصلح في هذا الفرع]** `lib/features/nutrition/presentation/nutrition_page.dart`: زر `"Set your daily targets"` داخل `_SummaryCard` كان يفتح `_TargetDialog` ويتجاهل النتيجة دون حفظها أو تحديث الشاشة.
6. **[مُصلح في هذا الفرع]** `nutrition_page.dart` و`food_search_page.dart`: قيم `meal_type` في الواجهة (`'Meal'`, `'Breakfast'`) لم تكن مطابقة لقيم CHECK في قاعدة البيانات (`breakfast`, `lunch`, `dinner`, `snack`, `pre_workout`, `post_workout`).
7. **[قيد المعالجة لاحقًا]** `ProfileSetupPage` و`ProfilePage` يحتويان على `Provider` مكرر (`profileRepositoryProvider`) يقرأ `Supabase.instance.client` مباشرة.
8. **[قيد المعالجة لاحقًا]** `BiometricsPage`: `_positive` يسمح بقيم `body_fat_pct > 100` رغم أن القيد في قاعدة البيانات `<= 100`.

### Security (المشكلات الأمنية)
- **جيد**: لا توجد `service_role` keys أو أسرار في الكود؛ الإعداد يمر عبر `--dart-define` في `AppEnv`.
- **جيد**: تفعيل RLS على جميع الجداول العشرة الأساسية + `food_catalog`، مع إضافة `0006_workout_log_plan_ownership.sql` لمنع ربط جلسة تمرين بخطة مستخدم آخر.
- **ملاحظة صلاحيات GitHub**: الحساب المتصل حاليًا (`nnn14300-coder`) يملك صلاحية `READ` فقط (`push: false`) على `AQazooz/fitforge` و`AQazooz/fitforge1`.
- **ملاحظة Workflow**: ملف `flutter_ci.yml` كان يفحص تنسيق `lib` فقط دون `test`، وقد سبب فشلًا في 9 ملفات عند تشغيل `dart format --output=none --set-exit-if-changed .`.

### Technical Debt (الديون التقنية)
- مزيج بين `ConsumerWidget` + Riverpod Providers و`StatefulWidget` + `FutureBuilder` مع استدعاءات مباشرة لـ `Supabase.instance.client` (يصعّب عزل المستودعات واختبار الشاشات).
- استخدام `Map<String, dynamic>` غير المُنمّط (Untyped maps) في معظم المستودعات والواجهات بدل نماذج Dart واضحة (`Model` classes).
- تضارب المراجع الموثقة لمشروع Supabase بين المستندات والبيئة الفعلية (تفاصيل في قسم Database).

### CI/CD (حالة الاختبارات والبناء)
- **Flutter CI** (`flutter_ci.yml`): على `main` Run #42 نجح؛ شُغّل محليًا على Flutter `3.47.2` (Dart `3.13.2`).
- **FitForge Web Preview** (`flutter_web.yml`): على `main` Run #16 فشل (تأكد محليًا بسبب غياب `web/` وعدم توافق Flutter `3.35.0`). على فرع `chore/restore-fitforge` نجح `flutter build web --release`.
- **Flutter Release** (`flutter_release.yml`): مهيأ لبناء Android AAB/APK وتوقيعها عند توفر أسرار GitHub. محليًا: **Android SDK غير مثبت** على الجهاز، لذا لم يُنفذ `flutter build apk --release`.

### Database (حالة Supabase والجداول)
تم فحص اتصال Supabase MCP المتاح، وظهر التالي:
- **المؤسسة المتصلة**: `ForgeLabs` (`ocmsdizqekchlemcixrf`)
- **المشروع المتصل**: `FitForge` (`ldsbwjuvdwforlshtruu`) — المنطقة `eu-central-1` — محرك PostgreSQL `17` (`17.6.1.141`) — الحالة الحالية **`INACTIVE` (متوقف/معلّق)**.
- **تضارب مرجعي يجب حسمه مع المالك**:
  - تعليمات المشروع ذكرت: `AQ Project` في `ap-southeast-2`.
  - ملفات `README.md` و`supabase/README.md` و`0001_fitforge_schema.sql` تذكر المرجع: `nhiuqjuwbahiffwltnzd`.
  - حساب MCP المتصل حاليًا يرى فقط المشروع `FitForge` (`ldsbwjuvdwforlshtruu`) في `eu-central-1` وحالته `INACTIVE` (مما يمنع استدعاء `list_tables` / `list_migrations` / `get_publishable_keys` حتى يتم استئنافه أو ربط المشروع الصحيح).
- **المهاجرات الموجودة في المستودع**:
  - `0001_fitforge_schema.sql` (10 جداول: `users_profiles`, `athlete_biometrics`, `exercises`, `workout_plans`, `workout_plan_days`, `workout_plan_exercises`, `workout_logs`, `workout_log_sets`, `nutrition_targets`, `nutrition_logs` + سياسات RLS + الفهارس)
  - `0002_workout_catalog_and_starter_plan.sql` (12 تمرينًا + دالة `create_starter_workout_plan()`)
  - `0003_index_workout_foreign_keys.sql`
  - `0004_food_catalog.sql` (`food_catalog` + 30 صنفًا غذائيًا)
  - `0005_nutrition_targets_unique_per_day.sql`
  - `0006_workout_log_plan_ownership.sql` (تشديد RLS لملكية الخطة عند الإدراج والتحديث)

### Next Actions (الخطوات التالية)
1. منح حساب `nnn14300-coder` صلاحية الكتابة (`Write`) على `AQazooz/fitforge1` (أو تسجيل الدخول بحساب `AQazooz`) لرفع `main` و`chore/restore-fitforge` وإنشاء الـ Pull Request فعليًا.
2. تأكيد مشروع Supabase المعتمد (`ldsbwjuvdwforlshtruu` أو `nhiuqjuwbahiffwltnzd` أو `AQ Project`) والموافقة على استعادة المشروع المعلق (`restore_project`) إذا كان `ldsbwjuvdwforlshtruu` هو المستهدف، للتحقق من الجداول والـ Advisors والسياسات فعليًا.
3. بعد دمج `chore/restore-fitforge`: البدء بالتنفيذ التدريجي حسب الترتيب المعتمد:
   - `feat/profile`: توحيد المزودات، دعم الوحدات الإمبراطورية، خيار `prefer_not_to_say`، وإدارة الصورة الشخصية والملف الشخصي الكامل.
   - `feat/workout`: إنشاء الخطط والأيام والتمارين المخصصة، التحقق من المدخلات، مؤقت الراحة أثناء الجلسة، وإدارة السجلات.
   - `feat/progress`: دمج إبراز التمارين، الرسوم البيانية للتقدم والقياسات، ومؤشرات الالتزام.
   - `feat/nutrition`: تعديل الوجبات، عرض الألياف، تحسين اختيار نوع الوجبة من قاعدة الأطعمة، وتقوية التحقق.
   - توحيد التعريب (العربية RTL + الإنجليزية) وإضافة شاشة الإعدادات.
