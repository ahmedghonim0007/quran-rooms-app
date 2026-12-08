plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.quranrooms.app"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    packaging {
        jniLibs {
            excludes += listOf("**/x86_64/**", "**/x86/**")
        }
    }

    defaultConfig {
        applicationId = "com.quranrooms.app"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    lint {
        checkReleaseBuilds = false
        abortOnError = false
    }

    signingConfigs {
        // One key for every release, committed next to the project, so each APK
        // installs over the last one. Never fall back to the debug key: AGP
        // generates a fresh random one per build machine, which is what broke
        // installing over a previous release.
        create("release") {
            storeFile = rootProject.file("../release.keystore")
            storePassword = "quranrooms2026"
            keyAlias = "quranrooms"
            keyPassword = "quranrooms2026"
            // Sign with every scheme the platform understands. v2 alone is
            // enough for modern Android, but an installer that only reads the
            // old JAR signature reports the package as invalid instead of
            // telling you it cannot verify it. The extra signature costs a few
            // kilobytes and removes that whole class of refusal.
            enableV1Signing = true
            enableV2Signing = true
            enableV3Signing = true
        }
    }

    // Telegram caps a document at 50 MB, and the arm64-only build only fits
    // under that with the native libraries deflated inside the apk. Android
    // extracts them on install, so nothing about the app changes. The universal
    // build keeps the default (stored, page aligned) packaging.
    packaging {
        jniLibs {
            useLegacyPackaging = (project.findProperty("legacyLibs") == "true")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = false
            isShrinkResources = false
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
