import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

fun firstExisting(vararg files: File): File? = files.firstOrNull { it.isFile }

val keyPropertiesFile: File? =
    firstExisting(
        file("/workspace/guolinguo-keys/key.properties"),
        rootProject.file("key.properties"),
        file("key.properties"),
    )

val keyProperties = Properties()
if (keyPropertiesFile != null) {
    FileInputStream(keyPropertiesFile).use { keyProperties.load(it) }
}

fun resolveStoreFile(path: String): File {
    val given = File(path)
    if (given.isAbsolute) return given
    val fromApp = file(path)
    if (fromApp.exists()) return fromApp
    val fromAndroid = rootProject.file(path)
    if (fromAndroid.exists()) return fromAndroid
    return fromApp
}

val hasReleaseSigning =
    keyProperties.getProperty("storeFile") != null &&
        keyProperties.getProperty("storePassword") != null &&
        keyProperties.getProperty("keyAlias") != null &&
        keyProperties.getProperty("keyPassword") != null &&
        resolveStoreFile(keyProperties.getProperty("storeFile")).isFile

android {
    namespace = "com.gustavobressan.guolinguo"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.gustavobressan.guolinguo"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseSigning) {
            create("release") {
                storeFile = resolveStoreFile(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                if (hasReleaseSigning) {
                    signingConfigs.getByName("release")
                } else {
                    logger.warn(
                        "WARNING: key.properties / upload keystore not found; " +
                            "signing the release build with the DEBUG key. " +
                            "Play Store will reject this APK/AAB.",
                    )
                    signingConfigs.getByName("debug")
                }
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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
