package com.fxnl.launcher

import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong

class MinecraftInstallerNative(private val storage: StorageManagerNative) {

    private val executor = Executors.newFixedThreadPool(4)
    private val http = OkHttpClient()
    private val cancelled = AtomicBoolean(false)
    private val installing = AtomicBoolean(false)

    @Volatile private var currentVersionId: String = ""
    @Volatile private var currentStage: String = "IDLE"
    @Volatile private var lastError: String = ""
    private val totalFiles = AtomicInteger(0)
    private val completedFiles = AtomicInteger(0)
    private val downloadedBytes = AtomicLong(0L)

    fun startInstall(versionId: String, versionJsonUrl: String): Pair<Boolean, String> {
        if (installing.get()) {
            return false to "Another installation is already in progress ($currentVersionId)"
        }
        cancelled.set(false)
        installing.set(true)
        currentVersionId = versionId
        currentStage = "FETCHING_METADATA"
        lastError = ""
        totalFiles.set(1)
        completedFiles.set(0)
        downloadedBytes.set(0L)

        executor.submit {
            try {
                runInstallPipeline(versionId, versionJsonUrl)
            } catch (e: Exception) {
                lastError = e.message ?: "Installation failed"
                currentStage = "FAILED"
                DiagnosticLogger.error("Installer", "Install failed for $versionId", e)
            } finally {
                installing.set(false)
            }
        }
        return true to "Installation started for $versionId"
    }

    private fun runInstallPipeline(versionId: String, versionJsonUrl: String) {
        val versionDir = File(storage.versionsDir, versionId).apply { mkdirs() }
        val versionJsonFile = File(versionDir, "$versionId.json")

        val jsonText = downloadText(versionJsonUrl)
        versionJsonFile.writeText(jsonText)
        val versionJson = JSONObject(jsonText)

        if (cancelled.get()) {
            currentStage = "CANCELLED"
            return
        }

        // Collect download tasks: client jar + libraries + asset index
        val tasks = mutableListOf<Triple<String, File, String>>()

        val clientDl = versionJson.optJSONObject("downloads")?.optJSONObject("client")
        if (clientDl != null) {
            tasks.add(
                Triple(
                    clientDl.getString("url"),
                    File(versionDir, "$versionId.jar"),
                    clientDl.optString("sha1", "")
                )
            )
        }

        val libraries = versionJson.optJSONArray("libraries")
        if (libraries != null) {
            for (i in 0 until libraries.length()) {
                val lib = libraries.getJSONObject(i)
                val artifact = lib.optJSONObject("downloads")?.optJSONObject("artifact") ?: continue
                val path = artifact.optString("path")
                val url = artifact.optString("url")
                if (path.isNotEmpty() && url.isNotEmpty()) {
                    tasks.add(Triple(url, File(storage.librariesDir, path), artifact.optString("sha1", "")))
                }
            }
        }

        totalFiles.set(tasks.size.coerceAtLeast(1))
        currentStage = "DOWNLOADING_FILES"

        for ((url, target, expectedSha1) in tasks) {
            if (cancelled.get()) {
                currentStage = "CANCELLED"
                return
            }
            if (!target.exists() || (expectedSha1.isNotEmpty() && sha1Hex(target) != expectedSha1)) {
                downloadBinaryWithRetry(url, target, expectedSha1, maxRetries = 3)
            }
            completedFiles.incrementAndGet()
        }

        // Asset index
        val assetIndex = versionJson.optJSONObject("assetIndex")
        if (assetIndex != null && !cancelled.get()) {
            currentStage = "FETCHING_ASSETS_INDEX"
            val indexId = assetIndex.getString("id")
            val indexUrl = assetIndex.getString("url")
            val indexesDir = File(storage.assetsDir, "indexes").apply { mkdirs() }
            val indexFile = File(indexesDir, "$indexId.json")
            indexFile.writeText(downloadText(indexUrl))
        }

        if (!cancelled.get()) {
            currentStage = "COMPLETED"
            DiagnosticLogger.info("Installer", "Completed installation of Minecraft $versionId")
        }
    }

    fun cancel(): Boolean {
        cancelled.set(true)
        currentStage = "CANCELLING"
        DiagnosticLogger.warn("Installer", "Cancellation requested for $currentVersionId")
        return true
    }

    fun getProgress(): JSONObject {
        val total = totalFiles.get().coerceAtLeast(1)
        val done = completedFiles.get()
        val pct = ((done.toDouble() / total.toDouble()) * 100.0).coerceIn(0.0, 100.0)
        return JSONObject().apply {
            put("version_id", currentVersionId)
            put("installing", installing.get())
            put("stage", currentStage)
            put("completed_files", done)
            put("total_files", total)
            put("progress_percent", pct)
            put("downloaded_bytes", downloadedBytes.get())
            put("error", lastError)
        }
    }

    private fun downloadText(url: String): String {
        val req = Request.Builder().url(url).get().build()
        return http.newCall(req).execute().use { resp ->
            if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code} for $url")
            resp.body?.string() ?: throw IllegalStateException("Empty response for $url")
        }
    }

    private fun downloadBinaryWithRetry(url: String, target: File, expectedSha1: String, maxRetries: Int) {
        target.parentFile?.mkdirs()
        var lastEx: Exception? = null
        repeat(maxRetries) {
            if (cancelled.get()) return
            try {
                val req = Request.Builder().url(url).get().build()
                http.newCall(req).execute().use { resp ->
                    if (!resp.isSuccessful) throw IllegalStateException("HTTP ${resp.code}")
                    val body = resp.body ?: throw IllegalStateException("Empty body")
                    body.byteStream().use { input ->
                        FileOutputStream(target).use { output ->
                            val buf = ByteArray(16384)
                            while (true) {
                                if (cancelled.get()) return
                                val read = input.read(buf)
                                if (read == -1) break
                                output.write(buf, 0, read)
                                downloadedBytes.addAndGet(read.toLong())
                            }
                        }
                    }
                }
                if (expectedSha1.isNotEmpty()) {
                    val actual = sha1Hex(target)
                    if (!actual.equals(expectedSha1, ignoreCase = true)) {
                        target.delete()
                        throw IllegalStateException("SHA-1 mismatch for ${target.name}")
                    }
                }
                return
            } catch (e: Exception) {
                lastEx = e
            }
        }
        throw lastEx ?: IllegalStateException("Failed downloading $url")
    }

    private fun sha1Hex(file: File): String {
        val md = MessageDigest.getInstance("SHA-1")
        file.inputStream().use { input ->
            val buf = ByteArray(8192)
            while (true) {
                val r = input.read(buf)
                if (r == -1) break
                md.update(buf, 0, r)
            }
        }
        return md.digest().joinToString("") { "%02x".format(it) }
    }
}
