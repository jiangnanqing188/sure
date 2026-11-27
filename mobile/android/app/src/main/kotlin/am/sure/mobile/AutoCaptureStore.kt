package am.sure.mobile

import android.content.Context
import android.net.Uri
import android.provider.OpenableColumns
import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

/**
 * Local-only native persistence for Android auto-capture:
 * - Persists user opt-in flags in SharedPreferences.
 * - Buffers payment notifications in a bounded private JSONL queue when the
 *   Flutter engine is not active (app in background or killed).
 * - Safely copies shared bill URIs into private cacheDir with a 50 MB guard.
 */
object AutoCaptureStore {
    private const val PREFS_NAME = "sure_auto_capture_prefs"
    private const val KEY_ENABLED = "auto_capture_enabled"
    private const val KEY_CAPTURE_WECHAT = "capture_wechat"
    private const val KEY_CAPTURE_BANK = "capture_bank"
    private const val QUEUE_FILE_NAME = "auto_capture_queue.jsonl"
    private const val MAX_QUEUE_LINES = 500
    private const val MAX_SHARED_FILE_BYTES = 50L * 1024L * 1024L

    private val queueLock = Any()

    data class Config(
        val enabled: Boolean,
        val captureWechat: Boolean,
        val captureBank: Boolean,
    )

    data class SharedFileCopy(
        val path: String,
        val name: String,
    )

    fun readConfig(context: Context): Config {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return Config(
            enabled = prefs.getBoolean(KEY_ENABLED, false),
            captureWechat = prefs.getBoolean(KEY_CAPTURE_WECHAT, true),
            captureBank = prefs.getBoolean(KEY_CAPTURE_BANK, true),
        )
    }

    fun writeConfig(context: Context, config: Config) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_ENABLED, config.enabled)
            .putBoolean(KEY_CAPTURE_WECHAT, config.captureWechat)
            .putBoolean(KEY_CAPTURE_BANK, config.captureBank)
            .apply()
    }

    fun appendNotification(
        context: Context,
        packageName: String,
        appLabel: String,
        title: String,
        text: String,
        postTimeMs: Long,
    ): Map<String, Any> {
        val id = UUID.randomUUID().toString()
        val obj = JSONObject()
            .put("id", id)
            .put("packageName", packageName)
            .put("appLabel", appLabel)
            .put("title", title)
            .put("text", text)
            .put("postTimeMs", postTimeMs)

        synchronized(queueLock) {
            val file = File(context.filesDir, QUEUE_FILE_NAME)
            val lines = if (file.exists()) {
                file.readLines(Charsets.UTF_8).filter { it.isNotBlank() }.toMutableList()
            } else {
                mutableListOf()
            }
            lines.add(obj.toString())
            val bounded = if (lines.size > MAX_QUEUE_LINES) {
                lines.subList(lines.size - MAX_QUEUE_LINES, lines.size)
            } else {
                lines
            }
            file.writeText(bounded.joinToString("\n") + "\n", Charsets.UTF_8)
        }

        return mapOf(
            "id" to id,
            "packageName" to packageName,
            "appLabel" to appLabel,
            "title" to title,
            "text" to text,
            "postTimeMs" to postTimeMs,
        )
    }

    fun drainNotifications(context: Context): List<Map<String, Any>> {
        val rawLines = synchronized(queueLock) {
            val file = File(context.filesDir, QUEUE_FILE_NAME)
            if (!file.exists()) {
                return emptyList()
            }
            val lines = file.readLines(Charsets.UTF_8).filter { it.isNotBlank() }
            file.delete()
            lines
        }

        val result = ArrayList<Map<String, Any>>(rawLines.size)
        for (line in rawLines) {
            try {
                val obj = JSONObject(line)
                result.add(
                    mapOf(
                        "id" to obj.optString("id", ""),
                        "packageName" to obj.optString("packageName", ""),
                        "appLabel" to obj.optString("appLabel", ""),
                        "title" to obj.optString("title", ""),
                        "text" to obj.optString("text", ""),
                        "postTimeMs" to obj.optLong("postTimeMs", 0L),
                    )
                )
            } catch (_: Exception) {
                // Skip malformed line without losing the rest of the queue.
            }
        }
        return result
    }

    fun copySharedUriToCache(context: Context, uri: Uri): SharedFileCopy? {
        val resolver = context.contentResolver
        val rawName = queryDisplayName(context, uri) ?: "shared_bill.csv"
        val safeName = rawName.replace(Regex("""[^\w.\-\u4e00-\u9fa5]"""), "_")
        val dir = File(context.cacheDir, "shared_imports")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        val destFile = File(dir, "${UUID.randomUUID()}_$safeName")

        return try {
            resolver.openInputStream(uri)?.use { input ->
                FileOutputStream(destFile).use { output ->
                    val buffer = ByteArray(16 * 1024)
                    var total = 0L
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > MAX_SHARED_FILE_BYTES) {
                            destFile.delete()
                            return null
                        }
                        output.write(buffer, 0, read)
                    }
                    output.flush()
                }
            } ?: run {
                destFile.delete()
                return null
            }
            if (destFile.length() == 0L) {
                destFile.delete()
                return null
            }
            SharedFileCopy(path = destFile.absolutePath, name = rawName)
        } catch (_: Exception) {
            destFile.delete()
            null
        }
    }

    private fun queryDisplayName(context: Context, uri: Uri): String? {
        if (uri.scheme == "file") {
            return uri.lastPathSegment
        }
        return try {
            context.contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx) else null
                } else {
                    null
                }
            } ?: uri.lastPathSegment
        } catch (_: Exception) {
            uri.lastPathSegment
        }
    }
}
