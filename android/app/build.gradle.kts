import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services") version "4.4.4" apply false
    id("dev.flutter.flutter-gradle-plugin")
}

// Debug builds use a separate package and local Firebase project.
if (file("google-services.json").isFile) {
    apply(plugin = "com.google.gms.google-services")
    tasks.matching { it.name == "processDebugGoogleServices" }.configureEach { enabled = false }
}

android {
    buildTypes.getByName("debug") {
        applicationIdSuffix = ".authcheck"
    }
    namespace = "ba.reflect.remedia"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "ba.reflect.remedia"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    val signing = rootProject.file("signing.properties")
    if (signing.isFile) {
        val local = Properties().apply { signing.inputStream().use { load(it) } }
        signingConfigs.create("localRelease") {
            storeFile = rootProject.file(local.getProperty("storeFile"))
            storePassword = rootProject.file(local.getProperty("passwordFile")).readText().trim()
            keyAlias = local.getProperty("keyAlias")
            keyPassword = storePassword
        }
        buildTypes.getByName("release").signingConfig = signingConfigs.getByName("localRelease")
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

dependencies { implementation("androidx.webkit:webkit:1.12.0") }
