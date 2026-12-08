pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    // Flutter 3.50 requires AGP 9.1.1+, and API 37's minor-version platform
    // (android-37.0) is only resolvable from 9.1.1.
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.0" apply false
    // Firebase (FCM/Crashlytics/Analytics/RemoteConfig). The app module applies
    // this only when google-services.json exists — see docs/FIREBASE_SETUP.md.
    id("com.google.gms.google-services") version "4.4.2" apply false
}

include(":app")
