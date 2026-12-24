import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// The permanent Plaza key. Its details come from android/key.properties (never
// committed) or from environment variables in the build workflow.
// See android/SIGNING.md.
val keyProps = Properties().apply {
    rootProject.file("key.properties").takeIf { it.exists() }?.inputStream()?.use { load(it) }
}
fun key(prop: String, env: String): String? = keyProps.getProperty(prop) ?: System.getenv(env)?.takeIf { it.isNotEmpty() }
val storePath = key("storeFile", "PLAZA_KEYSTORE")
val hasKey = storePath != null

android {
    namespace = "shop.plazapro.plaza"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "shop.plazapro.plaza"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = if (hasKey) "Plaza" else "Plaza test"
    }

    signingConfigs {
        if (hasKey) {
            create("plaza") {
                storeFile = file(storePath!!)
                storePassword = key("storePassword", "PLAZA_KEYSTORE_PASSWORD")
                keyAlias = key("keyAlias", "PLAZA_KEY_ALIAS") ?: "plaza"
                keyPassword = key("keyPassword", "PLAZA_KEY_PASSWORD") ?: storePassword
            }
        }
    }

    // People download this file themselves, and again at every update. Packed code makes it about half the size;
    // the phone unpacks it once while installing. (Google Play packs it by itself.)
    packaging {
        jniLibs {
            useLegacyPackaging = true
        }
    }

    buildTypes {
        release {
            if (hasKey) {
                signingConfig = signingConfigs.getByName("plaza")
            } else {
                // Without the key this is a test app. It has its own name and ID,
                // so nobody ends up with a "Plaza" that can never be updated.
                signingConfig = signingConfigs.getByName("debug")
                applicationIdSuffix = ".test"
            }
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

dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
}
