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
            if (requested.group == "androidx.media") {
                useVersion("1.7.0")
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
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
