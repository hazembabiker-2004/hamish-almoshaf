import java.io.FileInputStream
import java.util.Properties
import org.gradle.api.GradleException

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firebase Cloud Messaging بقرار حازم: إضافة google-services
// وتبعية firebase-messaging (أسفل) وخدمة الدفع الممتدة من
// FirebaseMessagingService تدخل فقط عند وجود google-services.json
// محلياً خارج Git (مستثنى في .gitignore). بدونه يدخل بديل
// src/noFirebase فلا تنكسر الترجمة ويبقى التطبيق كاملاً
// بالإشعارات المحلية، وبلا أي مفتاح في المستودع العام أبداً.
val hasGoogleServices = file("google-services.json").exists()
if (hasGoogleServices) {
    apply(plugin = "com.google.gms.google-services")
}

// توقيع الإصدار (مفتاح الرفع Upload Key) — لا مفتاح ولا كلمة مرور في
// المستودع العام أبداً. يقرأ الإعداد من ملف key.properties خارج Git:
// إما المسار في متغير البيئة HAMISH_KEY_PROPERTIES (الأفضل: ملف خارج
// مجلد المشروع أصلاً)، أو android/key.properties وهو مستثنى في
// .gitignore ويرفضه فاحص الأسرار tool/secret_scan.py إن دخل الشجرة.
// المثال الموثق بلا أي قيم: android/key.properties.example
// والشرح الكامل: play/12-aab-signing-and-size.md
// عند غياب الملف يوقّع الإصدار بمفتاح debug للقياس والتجربة فقط مع
// تحذير صريح، ولا يصلح ذلك AAB للنشر. وللبناء الرسمي اضبط
// HAMISH_REQUIRE_RELEASE_SIGNING=1 فيفشل البناء مغلقاً بلا مفتاح رفع
// بدل إنتاج حزمة موقعة خطأً بصمت.
val keyPropertiesFile = System.getenv("HAMISH_KEY_PROPERTIES")
    ?.takeIf { it.isNotBlank() }
    ?.let { File(it) }
    ?: rootProject.file("key.properties")
val keyProperties = Properties()
val hasReleaseKey = keyPropertiesFile.exists()
if (hasReleaseKey) {
    FileInputStream(keyPropertiesFile).use { keyProperties.load(it) }
    val requiredKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    val missingKeys = requiredKeys.filter { keyProperties.getProperty(it).isNullOrBlank() }
    if (missingKeys.isNotEmpty()) {
        // أسماء المفاتيح الناقصة فقط، لا أي قيمة أبداً.
        throw GradleException(
            "key.properties ناقص: ${missingKeys.joinToString(", ")} " +
                "(انظر android/key.properties.example)"
        )
    }
    if (!file(keyProperties.getProperty("storeFile")).exists()) {
        throw GradleException(
            "ملف مخزن المفتاح storeFile في key.properties غير موجود؛ " +
                "اجعله مساراً مطلقاً خارج المستودع"
        )
    }
} else if (System.getenv("HAMISH_REQUIRE_RELEASE_SIGNING") == "1") {
    throw GradleException(
        "HAMISH_REQUIRE_RELEASE_SIGNING=1 ولا يوجد key.properties؛ " +
            "أوقف البناء حتى لا يخرج AAB بلا مفتاح رفع"
    )
} else {
    logger.warn(
        "تحذير: لا يوجد key.properties؛ بناء الإصدار سيوقّع بمفتاح debug " +
            "للقياس والتجربة فقط ولا يصلح للنشر في Google Play"
    )
}

extensions.configure<com.android.build.api.dsl.ApplicationExtension>("android") {
    namespace = "app.hamishalmushaf.quran"
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    // HamishPushService في src/firebase لا يدخل إلا مع Firebase،
    // وبدونه يدخل البديل من src/noFirebase.
    sourceSets {
        getByName("main") {
            kotlin.directories.add(
                if (hasGoogleServices) "src/firebase/kotlin"
                else "src/noFirebase/kotlin"
            )
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "app.hamishalmushaf.quran"
        minSdk = 26
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // أصل بذرة المصحف مضغوط gzip أصلاً: لا يعاد ضغطه في الحزمة
    // حتى يبقى حجم التنزيل 653,855 بايت كما قيس (TANZIL_SLICE.md §9.3).
    androidResources {
        noCompress += "gz"
    }

    // 0.1.3 تشخيصية آمنة: المكتبات الأصلية مضغوطة في APK
    // وتستخرج عند التثبيت (extractNativeLibs=true) بدل تحميلها
    // مباشرة من الحزمة بمحاذاة صفحات 16KB كما في 0.1.2، فيزول
    // أي احتمال انهيار تحميل libflutter/libapp على أجهزة
    // سامسونج، وينكمش حجم التنزيل بضغط المكتبات. وملف
    // baseline profile الذي أضافه Gradle في 0.1.2 وحده يستبعد
    // حتى لا يبقى متغير إقلاع غير مختبر على الجهاز.
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
        resources {
            excludes += "assets/dexopt/baseline.prof"
            excludes += "assets/dexopt/baseline.profm"
        }
    }

    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                // مسار مطلق خارج المستودع هو المعتمد؛ النسبي يحسب من android/app.
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // بمفتاح الرفع عند وجود key.properties، وإلا debug للقياس
            // فقط مع التحذير أعلاه (وHAMISH_REQUIRE_RELEASE_SIGNING=1
            // يجعل غيابه فشلاً مغلقاً في بناء النشر الرسمي).
            signingConfig = if (hasReleaseKey) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            // 0.1.6 أعاد R8 وحده واختبره حازم على جهازه سامسونج
            // فعمل وبدون مشاكل، فثبت R8 وتقليص الموارد. 0.1.7
            // يعيد Firebase وحده فوقه بتهيئة يدوية عند تفعيل
            // المستخدم فقط، لا عند الإقلاع أبداً. قواعد
            // proguard-rules.pro كما هي (بلا تعمية أسماء، إبقاء
            // Flutter وJNI والمكونات المناداة بالاسم)، ولا ميزة
            // حذفت؛ R8 يزيل فقط كود مكتبات وموارد لا يصل إليها
            // أي مسار في التطبيق.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// ملحق google-services يطبق فقط عند وجود الملف محلياً خارج
// Git، فيولد موارد Firebase للبناء؛ بدونه يبقى التطبيق كاملاً
// بالإشعارات المحلية ولا مفتاح في المستودع العام.
if (file("google-services.json").exists()) {
    apply(plugin = "com.google.gms.google-services")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // FileProvider لمشاركة صورة الآية (share/ShareAyahChannelHandler)
    // صراحة، لا اعتماداً على تبعية عابرة من طبقة تضمين Flutter.
    // الإصدار نفسه المحسوم في البناء اليدوي (resolved.tsv).
    implementation("androidx.core:core:1.13.1")
    // Google Play In-App Updates الرسمي بقرار حازم: التحديث
    // التلقائي داخل التطبيق عبر Play وحده (مرن للبسيط وفوري
    // للكبير)، بلا محدّث ذاتي ولا إذن تثبيت ولا تنزيل APK.
    // الإصدار من وثائق Play الرسمية (app-update وحده، بلا
    // ktx حتى يبقى الحجم أصغر ما يمكن).
    implementation("com.google.android.play:app-update:2.1.0")
    // Firebase Cloud Messaging بقرار حازم: تدخل التبعية فقط عند
    // وجود google-services.json محلياً خارج Git، وبدونه يبقى
    // التطبيق كاملاً بالإشعارات المحلية وبلا أي مفتاح في المستودع.
    if (hasGoogleServices) {
        implementation("com.google.firebase:firebase-messaging:24.1.0")
    }
}
