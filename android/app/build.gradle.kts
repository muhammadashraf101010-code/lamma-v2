plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.muhammad.lamma2"
    // 37 ثابت: مكتبة في المشروع (flutter_webrtc التابعة لـLiveKit) بتشترط
    // compileSdk ≥ 37، وافتراضي Flutter الحالي 36 — ده كان سبب فشل
    // assembleRelease في بناء GitHub Actions رقم 1 (2026-12-07).
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.muhammad.lamma2"
        // minSdk 26 ثابت (قرار المشروع) — مش بنسيبه لافتراضي Flutter.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // ممنوع R8/minify/shrink هنا (درس Gymix: الـR8 وقّع نسخة
            // كاملة قبل كده) — التوقيع بمفاتيح الـdebug لحد ما يبقى
            // فيه keystore نشر رسمي.
            isMinifyEnabled = false
            isShrinkResources = false
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
