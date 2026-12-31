# Rules R8 reads for the release build.
#
# Flutter's Gradle plugin adds this file to the release build type when it
# exists, so it has to exist in the repository rather than being written by
# whoever happens to be building.
#
# The on-device text recogniser ships one model per script (Latin, Chinese,
# Japanese, Korean, Devanagari). Its entry point, TextRecognizer.initialize,
# names the option classes for every script even when only one model is in the
# build, so R8 reports the ones we do not ship as missing classes and fails
# :app:minifyReleaseWithR8.
#
# The app builds one recogniser, for Latin, in
# lib/data/inbody/inbody_reader.dart. The other scripts are never constructed,
# so their references are told to be ignored instead of pulling their models
# into the APK. This adds nothing to what ships: R8 still strips the classes,
# it just stops treating a reference we never follow as an error.

# Scripts this app does not use.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# The recogniser's own classes, and the common internals both the bundled and
# the Play-services builds reference.
-dontwarn com.google.mlkit.vision.text.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_common.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_bundled_common.**

# The bundled recogniser's classes, kept by name.
#
# ML Kit finds its own text recogniser through a generated registrar that it
# looks up by class name, so a class R8 renames is a class that cannot be
# found at run time. The release build crashed with
#   java.lang.NoClassDefFoundError: Lcom/google/mlkit/vision/text/latin/TextRecognizerOptions;
# while the debug build and every test passed, because only the release build
# is shrunk. `-dontwarn` above only silences the warning; these lines are what
# keep the classes present and named.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
# ML Kit's component discovery is reflective by design.
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.mlkit.common.internal.MlKitComponentDiscoveryService { *; }
