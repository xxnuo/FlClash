import com.android.build.api.variant.LibraryAndroidComponentsExtension
import java.io.File
import javax.inject.Inject
import org.gradle.api.DefaultTask
import org.gradle.api.file.DirectoryProperty
import org.gradle.api.file.FileSystemOperations
import org.gradle.api.provider.Property
import org.gradle.api.tasks.Input
import org.gradle.api.tasks.Optional
import org.gradle.api.tasks.OutputDirectory
import org.gradle.api.tasks.TaskAction
import org.gradle.kotlin.dsl.configure
import org.gradle.kotlin.dsl.register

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

extensions.configure<LibraryAndroidComponentsExtension> {
    onVariants { variant ->
        variant.sources.jniLibs?.addGeneratedSourceDirectory(
            stageLzcBridge,
            StageLzcBridgeTask::outputDirectory,
        )
    }
}
