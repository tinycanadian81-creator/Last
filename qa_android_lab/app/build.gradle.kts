plugins {
  id("com.android.application")
}

android {
  namespace = "com.aistudio.deaddrift.qalab"
  compileSdk { version = release(36) { minorApiLevel = 1 } }

  defaultConfig {
    applicationId = "com.aistudio.deaddrift.xkmpqz.qalab"
    minSdk = 24
    targetSdk = 36
    versionCode = 2
    versionName = "1.1-qa"

    ndk {
      abiFilters += listOf("arm64-v8a")
    }
  }

  androidResources {
    noCompress += listOf("glb", "gltf", "pck", "json")
    ignoreAssetsPattern = "!.svn:!.git:!.gitignore:!.ds_store:!*.scc:<dir>_*:!CVS:!thumbs.db:!picasa.ini:!*~"
  }

  signingConfigs {
    create("qaDebug") {
      storeFile = file("${rootDir}/../debug.keystore")
      storePassword = "android"
      keyAlias = "androiddebugkey"
      keyPassword = "android"
    }
  }

  buildTypes {
    debug {
      signingConfig = signingConfigs.getByName("qaDebug")
      isDebuggable = true
    }
    release {
      signingConfig = signingConfigs.getByName("qaDebug")
      isMinifyEnabled = false
      isCrunchPngs = false
    }
  }

  compileOptions {
    sourceCompatibility = JavaVersion.VERSION_11
    targetCompatibility = JavaVersion.VERSION_11
  }

  dependenciesInfo {
    includeInApk = false
    includeInBundle = false
  }
}

dependencies {
  implementation("org.godotengine:godot:4.8.0.stable")
  implementation("androidx.fragment:fragment-ktx:1.8.6")
  implementation("androidx.core:core-ktx:1.18.0")
}

// Variant 1A: restore all 98 QA Lab GLB assets before build from canonical Git sources.
val stageQaAssets = tasks.register<Exec>("stageQaAssets") {
  group = "verification"
  description = "Stages and SHA-256 verifies all 98 GLB assets into qa_android_lab/app/src/main/assets/qa_assets."
  val repoRoot = rootDir.parentFile
  val stagingScript = File(repoRoot, "tools/qa_staging/stage_qa_assets.py")
  val skipStaging = providers.gradleProperty("skipQaStaging").orNull == "true"
  onlyIf { !skipStaging && stagingScript.isFile }
  workingDir = repoRoot
  val pythonCmd = if (System.getProperty("os.name").lowercase().contains("win")) "python" else "python3"
  commandLine(pythonCmd, stagingScript.absolutePath, "--project-root", repoRoot.absolutePath)
}

tasks.named("preBuild") {
  dependsOn(stageQaAssets)
}

