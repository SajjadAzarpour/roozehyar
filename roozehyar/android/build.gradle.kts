allprojects {
    buildscript {
        // Several newer Flutter plugins pin AGP 8.12.1 in their buildscript
        // classpath; this machine's offline maven mirror only has 8.7.3 (the
        // version the app itself uses), so substitute on resolution.
        configurations["classpath"].resolutionStrategy.eachDependency {
            if (requested.group == "com.android.tools.build" &&
                requested.name == "gradle"
            ) {
                useVersion("8.7.3")
            }
        }
    }
    repositories {
        google()
        mavenCentral()
        maven("https://jitpack.io") {
            content { includeGroup("com.github.cafebazaar.Poolakey") }
        }
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)

    // The offline maven mirror on this machine is slightly older than the
    // versions newer plugin Android buildscripts request. These artifacts are
    // API-compatible minor bumps, so substitute to the mirrored versions.
    configurations.all {
        resolutionStrategy.eachDependency {
            if (requested.group == "androidx.annotation" &&
                requested.name == "annotation"
            ) {
                useVersion("1.8.1")
            }
            if (requested.group == "androidx.datastore") {
                useVersion("1.1.1")
            }
            if (requested.group == "androidx.core" &&
                requested.name == "core"
            ) {
                useVersion("1.13.1")
            }
            // image_picker_android requests these; mirror only has the below
            // (API-compatible minor versions).
            if (requested.group == "androidx.activity" &&
                requested.name == "activity"
            ) {
                useVersion("1.9.3")
            }
            if (requested.group == "androidx.exifinterface") {
                useVersion("1.3.6")
            }
            if (requested.group.startsWith("androidx.lifecycle") &&
                requested.version?.startsWith("2.7") == true
            ) {
                useVersion("2.8.7")
            }
            // Mirror holds the 1.7.3 coroutines POM without its jar; 1.7.1
            // is complete and API-compatible (requested by androidx 1.9.x).
            if (requested.group == "org.jetbrains.kotlinx" &&
                requested.name.startsWith("kotlinx-coroutines") &&
                requested.version == "1.7.3"
            ) {
                useVersion("1.7.1")
            }
            if (requested.group == "androidx.media") {
                useVersion("1.7.0")
            }
            // integration_test pulls the Android instrumented-test stack; the
            // mirror holds these exact versions without maven-metadata.xml,
            // so the loose 1.2+ style ranges must be pinned to resolve.
            if (requested.group.startsWith("androidx.test")) {
                if (requested.group == "androidx.test") {
                    if (requested.name == "runner") useVersion("1.6.1")
                    if (requested.name == "monitor") useVersion("1.7.1")
                    if (requested.name == "core") useVersion("1.6.1")
                }
                if (requested.group == "androidx.test.ext" &&
                    requested.name == "junit"
                ) {
                    useVersion("1.2.1")
                }
                if (requested.group == "androidx.test.services" &&
                    requested.name == "storage"
                ) {
                    useVersion("1.5.0")
                }
                if (requested.group == "androidx.test.espresso") {
                    if (requested.name == "espresso-core") useVersion("3.6.1")
                    if (requested.name == "espresso-idling-resource") {
                        useVersion("3.6.1")
                    }
                }
            }
            // The local mirror has the compatible Compose BOM 2024.10.00;
            // health's newer BOM only pins versions and has no API surface.
            if (requested.group == "androidx.compose" &&
                requested.name == "compose-bom"
            ) {
                useVersion("2024.10.00")
            }
            // Health Connect uses FragmentActivity APIs that are present in
            // the mirrored fragment artifact; the KTX wrapper is not mirrored.
            if (requested.group == "androidx.fragment" &&
                requested.name == "fragment-ktx"
            ) {
                useTarget("androidx.fragment:fragment:1.7.1")
            }
            if (requested.group == "com.android.tools" &&
                (requested.name == "desugar_jdk_libs" ||
                    requested.name == "desugar_jdk_libs_configuration")
            ) {
                useVersion("2.1.2")
            }
            if (requested.group == "org.jetbrains.kotlin" &&
                requested.name == "kotlin-gradle-plugin"
            ) {
                useVersion("2.0.21")
            }
        }
    }
}
subprojects {
    afterEvaluate {
        // tflite_flutter 0.11 pins compileSdk 31, which is not installed in
        // this workspace. The app targets 36, so compile the library against
        // the already-installed matching platform as well.
        if (name == "tflite_flutter") {
            val androidExtension = extensions.findByName("android")
                ?: error("tflite_flutter Android extension was not configured")
            val compileSdkSetter = androidExtension.javaClass.methods.firstOrNull {
                it.name == "setCompileSdk" && it.parameterCount == 1
            } ?: error("Could not override tflite_flutter compileSdk")
            compileSdkSetter.invoke(androidExtension, 36)
        }
    }
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
