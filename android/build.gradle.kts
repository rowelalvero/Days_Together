allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Some transitive plugins pin an older compileSdk than their own dependencies
// require (e.g. passkeys_doctor 1.4.0, pulled in by supabase_flutter, compiles
// against 35 while device_info_plus/package_info_plus need >= 36), which
// fails checkDebugAarMetadata. compileSdk only controls which APIs are visible
// at build time -- it does not change minSdk, targetSdk or runtime behavior.
// Remove once supabase_flutter ships a passkeys release with compileSdk >= 36.
val minPluginCompileSdk = 36
subprojects {
    val raiseCompileSdk = {
        extensions.findByType<com.android.build.gradle.LibraryExtension>()?.let { lib ->
            if ((lib.compileSdk ?: 0) < minPluginCompileSdk) {
                lib.compileSdk = minPluginCompileSdk
            }
        }
    }
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
