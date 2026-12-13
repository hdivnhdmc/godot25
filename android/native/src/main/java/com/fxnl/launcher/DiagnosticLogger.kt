package com.fxnl.launcher

import android.util.Log
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.ConcurrentLinkedDeque

object DiagnosticLogger {
    private const val TAG = "FXNL_LAUNCHER"
    private const val MAX_LINES = 1500
    private val buffer = ConcurrentLinkedDeque<String>()
    private var logFile: File? = null
    private val dateFormat = SimpleDateFormat("yyyy-MM-dd HH:mm:ss.SSS", Locale.US)

    private val secretPatterns = listOf(
        Regex("(?i)(access_token|refresh_token|id_token|xsts_token|mc_token|Authorization)\\s*[:=]\\s*[^\\s,;\"']+"),
        Regex("eyJ[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}\\.[A-Za-z0-9_-]{10,}")
    )

    fun init(logsDir: File) {
        if (!logsDir.exists()) logsDir.mkdirs()
        logFile = File(logsDir, "fxnl_launcher.log")
        info("DiagnosticLogger", "Initialized log stream at ${logFile?.absolutePath}")
    }

    fun redact(input: String): String {
        var sanitized = input
        for (pattern in secretPatterns) {
            sanitized = pattern.replace(sanitized, "[REDACTED_TOKEN]")
        }
        return sanitized
    }

    fun info(source: String, msg: String) = append("INFO", source, msg)
    fun warn(source: String, msg: String) = append("WARN", source, msg)
    fun error(source: String, msg: String, throwable: Throwable? = null) {
        val full = if (throwable != null) "$msg | ${throwable.javaClass.simpleName}: ${throwable.message}" else msg
        append("ERROR", source, full)
    }

    private fun append(level: String, source: String, rawMsg: String) {
        val safeMsg = redact(rawMsg)
        val line = "[${dateFormat.format(Date())}] [$level] [$source] $safeMsg"
        when (level) {
            "ERROR" -> Log.e(TAG, line)
            "WARN" -> Log.w(TAG, line)
            else -> Log.i(TAG, line)
        }
        buffer.addLast(line)
        while (buffer.size > MAX_LINES) {
            buffer.pollFirst()
        }
        try {
            logFile?.appendText("$line\n")
        } catch (_: Exception) {
        }
    }

    fun getLogs(limit: Int = 400): List<String> {
        val all = buffer.toList()
        return if (all.size <= limit) all else all.takeLast(limit)
    }

    fun clear() {
        buffer.clear()
        try {
            logFile?.writeText("")
        } catch (_: Exception) {
        }
    }
}
