import org.jetbrains.kotlin.gradle.dsl.JvmTarget
import java.io.File
import javax.inject.Inject

plugins {
    id("com.android.library")
}

android {
    namespace = "com.follow.clash.service"
    compileSdk = libs.versions.compileSdk.get().toInt()
    ndkVersion = libs.versions.ndkVersion.get()

    defaultConfig {
        minSdk = libs.versions.minSdk.get().toInt()
        consumerProguardFiles("consumer-rules.pro")
    }

    buildFeatures {
        aidl = true
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/CMakeLists.txt")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    sourceSets {
        // Unit tests live under android/tests/ instead of each module's src/test.
        getByName("test").java.setSrcDirs(listOf("../tests/service"))
        getByName("test").kotlin.setSrcDirs(listOf("../tests/service"))
    }
}

abstract class StageLzcBridgeTask : DefaultTask() {
    @get:Inject
    abstract val fileSystemOperations: FileSystemOperations

    @get:Input
    @get:Optional
    abstract val distDirPath: Property<String>

    @get:OutputDirectory
    abstract val outputDirectory: DirectoryProperty

    @TaskAction
    fun stage() {
        val out = outputDirectory.get().asFile
        fileSystemOperations.delete { delete(out) }
        out.mkdirs()

        val rawPath = distDirPath.orNull?.trim().orEmpty()
        if (rawPath.isEmpty()) return
        val distDir = File(rawPath)
        if (!distDir.isDirectory) return

        ABI_MAP.forEach { (sourceName, abiName) ->
            val candidate = distDir.resolve("$sourceName/liblzc_bridge.so")
            if (candidate.isFile) {
                candidate.copyTo(out.resolve("$abiName/liblzc_bridge.so"), overwrite = true)
            }
        }
    }

    companion object {
        private val ABI_MAP = linkedMapOf(
            "android-arm64" to "arm64-v8a",
            "android-arm" to "armeabi-v7a",
            "android-x64" to "x86_64",
            "android-x86" to "x86",
        )
    }
}

val stageLzcBridge =
    tasks.register<StageLzcBridgeTask>("stageLzcBridge") {
        outputs.upToDateWhen { false }
        distDirPath.set(providers.environmentVariable("LZC_BRIDGE_DIST_DIR"))
        outputDirectory.set(layout.buildDirectory.dir("lzc_bridge/jniLibs"))
    }

androidComponents {
    onVariants { variant ->
        variant.sources.jniLibs?.addGeneratedSourceDirectory(stageLzcBridge, StageLzcBridgeTask::outputDirectory)
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(project(":core"))
    implementation(project(":common"))
    implementation(libs.gson)
    implementation(libs.androidx.core)
    testImplementation(libs.junit)
    testImplementation(libs.kotlinx.coroutines.test)
}
