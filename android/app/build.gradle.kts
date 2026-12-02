plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val buildingBundle = gradle.startParameter.taskNames.any {
    it.substringAfterLast(':').startsWith("bundle", ignoreCase = true)
}

android {
    namespace = "hu.elizerpist.hajnal"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion
    if (buildingBundle) {
        assetPacks += listOf(":offline_models")
    } else {
        sourceSets.getByName("main").assets.srcDir("../../build/dictation-assets")
    }
    androidResources { noCompress += listOf("bin", "onnx") }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "hu.elizerpist.hajnal"
        ndk { abiFilters += setOf("arm64-v8a", "x86_64") }
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["buildCommit"] = System.getenv("HAJNAL_BUILD_SHA") ?: "local"
    }

    signingConfigs {
        create("hajnalCi") {
            val keyPath = System.getenv("HAJNAL_KEYSTORE_PATH")
            if (keyPath != null) {
                storeFile = file(keyPath)
                storePassword = System.getenv("HAJNAL_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("HAJNAL_KEY_ALIAS")
                keyPassword = System.getenv("HAJNAL_KEYSTORE_PASSWORD")
            }
        }
    }
    buildTypes {
        getByName("profile") { signingConfig = signingConfigs.getByName("hajnalCi") }
        getByName("release") { signingConfig = signingConfigs.getByName("hajnalCi") }
    }

}

val verifyDictationModels by tasks.registering(Exec::class) {
    workingDir = rootProject.projectDir.parentFile
    commandLine("python3", "scripts/prepare_dictation_models.py", "--verify-only")
}
tasks.matching { it.name == "preBuild" }.configureEach { dependsOn(verifyDictationModels) }

flutter {
    source = "../.."
}


dependencies {
    implementation("androidx.core:core:1.18.0")
    // Flutter's integration_test brings an older runner into debugRuntimeClasspath.
    debugImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
    androidTestImplementation("androidx.test.uiautomator:uiautomator:2.3.0")
}
