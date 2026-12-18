import java.util.Base64
import javax.imageio.ImageIO
import groovy.json.JsonSlurper
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Local QA and production have independent application IDs and signers.
val upload = Properties()
rootProject.file("key.properties").takeIf { it.isFile }?.inputStream()?.use { upload.load(it) }
val hasUploadKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !upload.getProperty(it).isNullOrBlank() }

// Keep the full offline edition available. One flag selects both the
// Dart download paths and the corresponding Android asset exclusions.
val compact = providers.gradleProperty("dart-defines").orNull.orEmpty()
    .split(",").any { it == Base64.getEncoder().encodeToString("BARAKA_COMPACT=true".toByteArray()) }

val compactRes = layout.buildDirectory.dir("generated/compact/res")
val compactSounds = tasks.register<Copy>("prepareCompactSounds") {
    val raw = file("src/main/res/raw")
    for (sound in raw.listFiles().orEmpty().filter { it.name.startsWith("azan_") }) {
        from(raw.resolve("prayer_chime.mp3")) {
            rename { sound.name }
        }
    }
    into(compactRes.map { it.dir("raw") })
}

android {
    if (compact) {
        packaging.jniLibs.useLegacyPackaging = true
        packaging.jniLibs.excludes.add("lib/x86/**")
        sourceSets.maybeCreate("qaRelease").res.srcDir(compactRes)
        if (project.hasProperty("split-per-abi")) splits.abi.isUniversalApk = true
    }

    namespace = "com.example.baraka30"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "app.baraka30.worship"
        manifestPlaceholders["appLabel"] = "Baraka"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasUploadKey) {
            create("upload") {
                storeFile = rootProject.file(upload.getProperty("storeFile"))
                storePassword = upload.getProperty("storePassword")
                keyAlias = upload.getProperty("keyAlias")
                keyPassword = upload.getProperty("keyPassword")
            }
        }
    }

    flavorDimensions += "distribution"
    productFlavors {
        create("production") {
            dimension = "distribution"
            if (hasUploadKey) signingConfig = signingConfigs.getByName("upload")
        }
        create("qa") {
            dimension = "distribution"
            applicationIdSuffix = ".qa"
            versionNameSuffix = "-qa"
            manifestPlaceholders["appLabel"] = "Baraka Test"
            signingConfig = signingConfigs.getByName("debug")
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
        }
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}

// Never permit a production release from unsigned or unreviewed inputs.
val verifyPublication by tasks.registering(Exec::class) {
    workingDir(rootProject.projectDir.parentFile)
    val python = if (System.getProperty("os.name").startsWith("Windows")) "python" else "python3"
    commandLine(python, "tool/phase0.py", "release")
    doFirst {
        check(hasUploadKey && rootProject.file(upload.getProperty("storeFile")).isFile) {
            "Missing production upload credentials. See docs/TESTING_AND_RELEASE_RUNBOOK.md."
        }
        check(upload.getProperty("keyAlias") != "androiddebugkey" &&
            rootProject.file(upload.getProperty("storeFile")).name != "debug.keystore") {
            "Production must use an independent upload key."
        }
    }
}

tasks.matching {
    it.name in setOf("preProductionReleaseBuild", "packageProductionRelease",
        "bundleProductionRelease", "assembleProductionRelease", "packageProductionReleaseBundle")
}.configureEach {
    dependsOn(verifyPublication)
}


if (compact) {
    tasks.matching { it.name == "preQaReleaseBuild" }.configureEach {
        dependsOn(compactSounds)
    }
    val catalog = rootProject.file("../assets/data/downloads.json")
    val downloads = (JsonSlurper().parse(catalog) as Map<*, *>)["files"] as Map<*, *>
    tasks.withType<Copy>().matching { it.name == "copyFlutterAssetsQaRelease" }.configureEach {
        inputs.file(catalog)
        for (key in downloads.keys.filterIsInstance<String>()) {
            exclude("**/flutter_assets/" + key, "flutter_assets/" + key, key)
        }
        // Encode only the packaged tour pictures at mobile JPEG quality.
        // Always read originals so repeated builds never compound compression.
        val pictures = rootProject.file("../assets/onboarding")
        doLast {
            val output = (this as Copy).destinationDir.resolve("flutter_assets/assets/onboarding")
            for (original in pictures.listFiles().orEmpty().filter { it.extension == "jpg" }) {
                val target = output.resolve(original.name)
                val picture = ImageIO.read(original)
                target.outputStream().use { check(ImageIO.write(picture, "jpg", it)) }
            }
        }
    }
}
