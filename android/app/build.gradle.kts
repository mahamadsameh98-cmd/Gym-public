import java.io.FileInputStream
import java.util.Properties
plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = file(keystoreProperties["storeFile"] as String)
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
    namespace = "com.gymreach.gym_reach"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.gymreach.gym_reach"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        // One architecture, and only one. The build already targets arm64, so
        // the Dart engine and the app's own code are arm64 only; what was left
        // in the package was four JNI libraries that dependencies ship for
        // every ABI. On a 32-bit phone that is worse than no APK at all: the
        // package installs, because the package manager sees native libraries
        // it recognises, and then dies at startup because there is no engine
        // for its architecture. Filtering the ABIs here makes the package say
        // what it is.
        ndk {
            abiFilters += listOf("arm64-v8a")
        }
    }

    // The filter above is not enough on its own: Flutter's Gradle plugin sets
    // abiFilters from --target-platform, and the libraries that still reached
    // the package are AAR-provided JNI libs for the other ABIs. Packaging
    // excludes are the rule that strips them.
    packaging {
        jniLibs {
            excludes += listOf(
                "lib/armeabi-v7a/**",
                "lib/x86/**",
                "lib/x86_64/**",
            )
        }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("release")
            // R8 is OFF in the release build, on purpose.
            //
            // It was on by Flutter's default and its rules file was never
            // named here, so android/app/proguard-rules.pro was dead text: R8
            // renamed the on-device recogniser's classes and the release build
            // crashed on a real phone with
            //   NoClassDefFoundError: Lcom/google/mlkit/vision/text/latin/TextRecognizerOptions;
            // while the debug build and every test passed.
            //
            // Turning minification off is the smaller risk: the package is
            // already ~48 MB, the bytes it saves are not worth a class that a
            // library looks up by name, and no library can lose a class that
            // was never removed. The rules file stays in the repository for the
            // day this is turned back on, and that day starts with an APK whose
            // dex is checked for the classes every library looks up by name.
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


android {
    compileOptions {
        isCoreLibraryDesugaringEnabled = true
    }
}

// The text recogniser's model ships inside this APK.
//
// It used to be the Play-services copy: the plugin's bundled artifact was
// excluded and the unbundled one added, so the APK stayed smaller and the model
// arrived through Google Play services. The cost of that was the first read on
// a fresh phone: the model is downloaded on first use, and every request made
// before the download finishes returns nothing — a member photographs his
// report and gets a blank form. The bundled model is about 1.3 MB and reads
// from the first second, which is the right trade for the one feature whose
// failure looks like the app being broken.
// The recogniser, spelled out.
//
// Leaving it to the plugin was not enough: the Play-services flavour reached
// the package anyway, through the plugin or through google_mlkit_commons, and
// the APK came out byte-for-byte the same size as the build that excluded the
// model. So the bundled artifact is named here and the Play-services one is
// excluded by name, and the build is only accepted when the model file is
// actually inside the APK.
configurations.all {
    // Only the unbundled text-recognition artifact is excluded. Excluding the
    // shared common module or the barcode one breaks the scanner that shares
    // them: R8 failed on com.google.mlkit.vision.barcode.BarcodeScanner, which
    // mobile_scanner needs for the QR code.
    exclude(group = "com.google.android.gms", module = "play-services-mlkit-text-recognition")
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.google.mlkit:text-recognition:16.0.1")
}
