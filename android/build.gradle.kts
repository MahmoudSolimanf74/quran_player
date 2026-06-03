allprojects {
    repositories {
        google()
        mavenCentral()
        maven { url = uri("https://jitpack.io") }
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
subprojects {
    project.evaluationDependsOn(":app")
}
subprojects {
    fun configureNamespace() {
        val android = extensions.findByName("android")
        if (android != null) {
            try {
                val getNamespace = android.javaClass.getMethod("getNamespace")
                val setNamespace = android.javaClass.getMethod("setNamespace", String::class.java)
                val current = getNamespace.invoke(android) as? String
                if (current == null || current.isEmpty()) {
                    val fallbackNamespace = "com.quranplayer.${project.name.replace("-", ".").replace("_", ".")}"
                    setNamespace.invoke(android, fallbackNamespace)
                    println("Injected namespace '$fallbackNamespace' for project '${project.name}'")
                }
            } catch (e: Exception) {
                // Ignore if method does not exist
            }

            try {
                var currentSdk: Int? = null
                try {
                    val getCompileSdk = android.javaClass.getMethod("getCompileSdk")
                    val sdkVal = getCompileSdk.invoke(android)
                    if (sdkVal is Int) {
                        currentSdk = sdkVal
                    }
                } catch (e: Exception) {
                    // Ignore
                }

                if (currentSdk == null) {
                    try {
                        val getCompileSdkVersion = android.javaClass.getMethod("getCompileSdkVersion")
                        val sdkVal = getCompileSdkVersion.invoke(android)
                        if (sdkVal is Int) {
                            currentSdk = sdkVal
                        } else if (sdkVal is String) {
                            val match = Regex("""\d+""").find(sdkVal)
                            if (match != null) {
                                currentSdk = match.value.toIntOrNull()
                            }
                        }
                    } catch (e: Exception) {
                        // Ignore
                    }
                }

                if (currentSdk == null || currentSdk < 34) {
                    val compileSdkVersionMethod = android.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType ?: java.lang.Integer.TYPE)
                    compileSdkVersionMethod.invoke(android, 34)
                    println("Forced compileSdkVersion to 34 (was $currentSdk) for subproject '${project.name}'")
                } else {
                    println("Subproject '${project.name}' already has compileSdkVersion $currentSdk (>= 34), skipping force")
                }
            } catch (e: Exception) {
                println("Could not force compileSdkVersion for subproject '${project.name}': $e")
            }
        }

        // Clean obsolete package attribute in AndroidManifest.xml for AGP 8+ compatibility
        try {
            val manifestFile = File(projectDir, "src/main/AndroidManifest.xml")
            if (manifestFile.exists()) {
                var content = manifestFile.readText()
                if (content.contains("package=\"")) {
                    content = content.replace(Regex("""package="[^"]*""""), "")
                    manifestFile.writeText(content)
                    println("Removed package attribute from manifest of subproject '${project.name}'")
                }
            }
        } catch (e: Exception) {
            println("Failed to modify manifest for subproject '${project.name}': $e")
        }
    }

    if (state.executed) {
        configureNamespace()
    } else {
        afterEvaluate {
            configureNamespace()
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
