import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Aligné sur prepahub : la CI écrit android/key.properties et le keystore,
// pour que les mises à jour s'installent par-dessus l'ancienne version.
val keyProps = Properties().apply {
    val file = rootProject.file("key.properties")
    if (file.exists()) file.inputStream().use { load(it) }
}

android {
    namespace = "com.devious.devious"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.devious.client"
        // flutter_secure_storage demande Android 23+ ; 24 est la cible sûre.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Un tag v1.2.3 fixe la version ; sur une branche on garde celle de pubspec.
        val tagVersion = System.getenv("GIT_TAG")
            ?.takeIf { it.startsWith("v") }
            ?.removePrefix("v")
        versionName = tagVersion ?: flutter.versionName
        versionCode = System.getenv("BUILD_NUMBER")?.toIntOrNull() ?: flutter.versionCode
    }

    signingConfigs {
        if (keyProps.containsKey("storeFile")) {
            create("release") {
                storeFile = file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
        }
    }

    // Le lint de release d'AGP 9 est cassé par une dépendance des plugins
    // (voir android/build.gradle.kts). L'analyse statique Dart reste en CI.
    lint {
        checkReleaseBuilds = false
        abortOnError = false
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
