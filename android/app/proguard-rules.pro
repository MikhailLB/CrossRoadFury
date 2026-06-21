# Keep Flutter runtime + plugins
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugins.** { *; }

# Suppress warnings for the deferred-component play core helper
-dontwarn com.google.android.play.core.**

# Firebase (messaging + app check)
-keep class com.google.firebase.** { *; }
-dontwarn com.google.firebase.**

# AppsFlyer attribution SDK
-keep class com.appsflyer.** { *; }
-dontwarn com.appsflyer.**

# WebView channel
-keep class io.flutter.plugins.webviewflutter.** { *; }

# JNI bindings used by ndk-style plugins (e.g. flutter_soloud)
-keepclasseswithmembernames class * {
    native <methods>;
}

# Parcelable creators
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# Drop release-time logging — reduces APK size and silences chatter.
-assumenosideeffects class android.util.Log {
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
