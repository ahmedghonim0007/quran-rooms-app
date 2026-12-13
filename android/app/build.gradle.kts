import java.util.Properties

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
        // 26, not Flutter's 24: Quran Lab's SDK asks for it, and Android 7 is
        // gone from the phones this app is for. Nothing else in the app needs
        // more than 24.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // A build asked for arm64 only must not carry the other ABI's plugin
        // libraries: nothing can load them next to a 64-bit engine, and they
        // cost about 14 MB of the download.
        val targetPlatforms = (project.findProperty("target-platform") as String?) ?: ""
        if (targetPlatforms.isNotEmpty() && !targetPlatforms.contains("android-arm,")) {
            ndk {
                abiFilters += if (targetPlatforms.contains("android-arm64")) "arm64-v8a" else "armeabi-v7a"
            }
        }

        // Quran Lab's apps key. It never goes into the repository: it is read
        // from -PQURANLAB_KEY, the environment, or android/local.properties,
        // and an empty one simply leaves the SDK switched off.
        val quranLabKey = (project.findProperty("QURANLAB_KEY") as String?)
            ?: System.getenv("QURANLAB_KEY")
            ?: (rootProject.file("local.properties").takeIf { it.exists() }?.let { f ->
                Properties().apply { f.inputStream().use { load(it) } }.getProperty("QURANLAB_KEY")
            })
            ?: ""
        buildConfigField("String", "QURANLAB_KEY", "\"$quranLabKey\"")
    }

    buildFeatures {
        buildConfig = true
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

dependencies {
    // Quran Lab's TajweedFormer: the second engine behind تسميع. It brings its
    // own core and downloads its model on first use; with no key compiled in,
    // the app never opens it and stays on the letters-only model.
    implementation("ai.quranlab:tajweedformer:4.1.1")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
