# Flutter ProGuard/R8 Rules
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Play Core & Deferred Components
-dontwarn com.google.android.play.core.**
-dontwarn io.flutter.embedding.engine.deferredcomponents.**
-dontwarn com.google.**

# Supabase / Realtime / Gotrue / Postgrest
-keep class io.supabase.** { *; }

# Network & IO
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**

# Keep data models and serialization helpers
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# AndroidX / Lifecycle
-keep class androidx.lifecycle.** { *; }

# Desugaring
-dontwarn java.time.**

# Suppress missing class warnings so R8 completes compilation
-ignorewarnings
