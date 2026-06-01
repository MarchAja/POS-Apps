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

    // Workaround: paksa semua plugin Flutter compile dengan SDK 36 yang sama
    // dengan app. Beberapa plugin (file_picker, dll) di-publish dengan
    // compileSdk lebih lama dan akan di-reject oleh AGP modern.
    afterEvaluate {
        if (project.hasProperty("android")) {
            val androidExt = project.extensions.findByName("android")
            if (androidExt != null) {
                try {
                    val setCompileSdkVersion = androidExt.javaClass.getMethod(
                        "setCompileSdkVersion",
                        Int::class.java
                    )
                    setCompileSdkVersion.invoke(androidExt, 36)
                } catch (_: Exception) {
                    // Beberapa plugin pakai DSL lain; abaikan
                }
            }
        }
    }

    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
