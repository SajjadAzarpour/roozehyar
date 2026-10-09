import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    FileInputStream(keystorePropertiesFile).use { keystoreProperties.load(it) }
}
if (gradle.startParameter.taskNames.any { it.contains("release", ignoreCase = true) }) {
    require(keystorePropertiesFile.exists()) {
        "Release signing requires android/key.properties and the Fastino release keystore."
    }
}

android {
    namespace = "ir.roozehyar.roozehyar"
    // camera_android now compiles against API 36; keep the app explicit so
    // local and CI builds do not depend on a plugin warning fallback.
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        // Required by flutter_local_notifications (java.time on older API levels).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "ir.roozehyar.roozehyar"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // Health Connect requires API 26 for the optional read-only steps
        // integration exposed in Settings.
        minSdk = 26
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = rootProject.file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Production builds always use the dedicated developer keystore.
            signingConfig = signingConfigs.getByName("release")
        }
    }

    packaging {
        jniLibs {
            // Lossless APK compression keeps all supported Flutter ABIs while
            // Android extracts the selected device libraries at installation.
            useLegacyPackaging = true
            // Flutter has no 32-bit Intel runtime. The dependency's lone x86
            // TFLite library cannot be used by any supported app target.
            excludes += "lib/x86/**"
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.github.cafebazaar.Poolakey:poolakey:2.2.0")
}

// Photo inference uses the TFLite CPU interpreter. The Flutter plugin also
// declares an optional GPU delegate whose 2.11 artifact has unresolved R8
// references in this build, so keep the unused GPU runtime out of the APK.
configurations.configureEach {
    exclude(group = "org.tensorflow", module = "tensorflow-lite-gpu")
}

flutter {
    source = "../.."
}
