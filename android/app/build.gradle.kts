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

// The release key is a file on the machine that builds the handover APK, not
// something in the repository: key.properties is written by the release
// workflow just before it signs, and a checkout without it (a developer's
// clone, the emulator run) must still be able to build. Asking for it
// unconditionally made every Gradle build without the key fail with
// "null cannot be cast to non-null type kotlin.String", which is what the
// emulator run hit the moment it tried to install the app.
val hasReleaseKey = keystorePropertiesFile.exists() &&
    keystoreProperties["keyAlias"] != null &&
    keystoreProperties["storeFile"] != null

android {
    signingConfigs {
        if (hasReleaseKey) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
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

    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            // With no key on the machine, the debug key is what a build
            // that is not a handover gets. The release workflow always writes one.
            signingConfig = signingConfigs.findByName("release")
                ?: signingConfigs.getByName("debug")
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

            // One architecture, and only one, in the handover build.
            //
            // This used to sit in defaultConfig, which meant the debug build
            // was arm64-only too — and an arm64-only APK on an x86_64 emulator
            // installs (the package manager sees native libraries it knows) and
            // then dies at startup, which is exactly what the device job saw:
            // "0 tests passed. Error waiting for a debug connection: The log
            // reader stopped unexpectedly". The emulator is how a release-only
            // crash is supposed to be caught, so the device build has to carry
            // the device's own architecture.
            ndk {
                abiFilters.clear()
                abiFilters += listOf("arm64-v8a")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

// The ABI filter above is not enough on its own: Flutter's Gradle plugin sets
// abiFilters from --target-platform, and the libraries that still reached the
// package are AAR-provided JNI libs for the other ABIs. Stripping them is a
// release rule: on the debug build the emulator needs its own architecture.
androidComponents {
    onVariants(selector().withBuildType("release")) { variant ->
        variant.packaging.jniLibs.excludes.addAll(
            listOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**")
        )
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

// The text recogniser's model ships inside this APK, not in Play services.
//
// The model is downloaded on first use when it lives in Play services, and
// every request made before that download finishes returns nothing: a member
// photographs his report and gets a blank form. Bundled, it reads from the
// first second, which is the right trade for the one feature whose failure
// looks like the app being broken.
// The recogniser is two artifacts, and both have to reach the package.
//
//   com.google.mlkit:text-recognition        the bundled model and pipeline
//   play-services-mlkit-text-recognition     the API the plugin is compiled
//                                            against: TextRecognizerOptions,
//                                            TextRecognition, TextRecognizer
//
// The second arrives as a compile dependency of the first. Until 2.5.11 this
// file excluded it by name while naming the bundled artifact, trying to force
// the model into the package. The build still compiled, because the plugin
// compiles against its own copy, but the dex came out without
// com.google.mlkit.vision.text.latin.TextRecognizerOptions and every release
// build died on the first read with NoClassDefFoundError while debug and the
// tests passed. Nothing is excluded now.

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
    implementation("com.google.mlkit:text-recognition:16.0.1")
}
