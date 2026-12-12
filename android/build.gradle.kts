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
subprojects {
    // Correctif AGP 8 : certains plugins (ex. on_audio_query_android) ne déclarent pas
    // de `namespace`, ce qu'AGP 8 exige. On en injecte un par défaut via réflexion
    // (sans dépendre des types AGP dans ce script). Enregistré AVANT
    // evaluationDependsOn pour ne pas viser un projet déjà évalué.
    afterEvaluate {
        val androidExt = extensions.findByName("android") ?: return@afterEvaluate
        // 1) Namespace par défaut (AGP 8) pour les plugins qui n'en déclarent pas.
        try {
            val getNs = androidExt.javaClass.getMethod("getNamespace")
            if (getNs.invoke(androidExt) == null) {
                val ns = project.group.toString().ifEmpty { "fadeplay.${project.name}" }
                androidExt.javaClass
                    .getMethod("setNamespace", String::class.java)
                    .invoke(androidExt, ns)
            }
        } catch (_: Exception) {
            // extension Android sans propriété namespace : on ignore
        }
        // 2) Compatibilité Java -> 17 via android.compileOptions (respecté par AGP),
        //    pour s'aligner sur Kotlin et éviter "Inconsistent JVM-target".
        try {
            val co = androidExt.javaClass.getMethod("getCompileOptions").invoke(androidExt)
            val v17 = org.gradle.api.JavaVersion.VERSION_17
            co.javaClass.methods
                .firstOrNull { it.name == "setSourceCompatibility" && it.parameterCount == 1 }
                ?.invoke(co, v17)
            co.javaClass.methods
                .firstOrNull { it.name == "setTargetCompatibility" && it.parameterCount == 1 }
                ?.invoke(co, v17)
        } catch (_: Exception) {
            // pas de compileOptions exploitable : on ignore
        }
        // 3) compileSdk -> 36 : certains plugins ciblent un SDK trop ancien (33)
        //    pour leurs propres dépendances (ex. exifinterface exige 34+).
        try {
            val setSdk = androidExt.javaClass.methods
                .firstOrNull { it.name == "setCompileSdk" && it.parameterCount == 1 }
            if (setSdk != null) {
                setSdk.invoke(androidExt, 36)
            } else {
                androidExt.javaClass.methods
                    .firstOrNull {
                        it.name == "compileSdkVersion" && it.parameterCount == 1 &&
                            it.parameterTypes[0] == Int::class.javaPrimitiveType
                    }
                    ?.invoke(androidExt, 36)
            }
        } catch (_: Exception) {
            // compileSdk non modifiable : on ignore
        }
    }

    // 3) Kotlin -> jvmTarget 17 (l'autre moitié de l'alignement).
    tasks.configureEach {
        if (this::class.java.name.contains("KotlinCompile")) {
            try {
                val ko = this::class.java.getMethod("getKotlinOptions").invoke(this)
                ko.javaClass.getMethod("setJvmTarget", String::class.java)
                    .invoke(ko, "17")
            } catch (_: Exception) {
                // tâche Kotlin sans kotlinOptions exploitable : on ignore
            }
        }
    }

    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
