# Flutter ProGuard/R8 Rules
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Supabase / Realtime / Gotrue / Postgrest
-keep class io.supabase.** { *; }

# Keep data models and serialization helpers
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}

# AndroidX / Lifecycle
-keep class androidx.lifecycle.** { *; }

# Desugaring
-dontwarn java.time.**
