package am.sure.mobile

import android.content.ComponentName
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val AUTO_CAPTURE_CHANNEL = "am.sure.mobile/auto_capture"
    }

    private var autoCaptureChannel: MethodChannel? = null
    private var pendingSharedFile: AutoCaptureStore.SharedFileCopy? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIncomingIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            AUTO_CAPTURE_CHANNEL,
        )
        autoCaptureChannel = channel

        SureNotificationListenerService.onLiveNotification = {
            runOnUiThread {
                autoCaptureChannel?.invokeMethod("onNotificationQueued", null)
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumePendingSharedFile" -> {
                    val file = pendingSharedFile
                    pendingSharedFile = null
                    if (file == null) {
                        result.success(null)
                    } else {
                        result.success(
                            mapOf(
                                "path" to file.path,
                                "name" to file.name,
                            )
                        )
                    }
                }

                "isNotificationListenerEnabled" -> {
                    result.success(isNotificationListenerEnabled())
                }

                "openNotificationListenerSettings" -> {
                    try {
                        val settingsIntent = Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(settingsIntent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }

                "getAutoCaptureConfig" -> {
                    val cfg = AutoCaptureStore.readConfig(applicationContext)
                    result.success(
                        mapOf(
                            "enabled" to cfg.enabled,
                            "captureWechat" to cfg.captureWechat,
                            "captureBank" to cfg.captureBank,
                        )
                    )
                }

                "setAutoCaptureConfig" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    val captureWechat = call.argument<Boolean>("captureWechat") ?: true
                    val captureBank = call.argument<Boolean>("captureBank") ?: true
                    AutoCaptureStore.writeConfig(
                        applicationContext,
                        AutoCaptureStore.Config(
                            enabled = enabled,
                            captureWechat = captureWechat,
                            captureBank = captureBank,
                        ),
                    )
                    result.success(true)
                }

                "drainQueuedNotifications" -> {
                    val queued = AutoCaptureStore.drainNotifications(applicationContext)
                    result.success(queued)
                }

                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        SureNotificationListenerService.onLiveNotification = null
        autoCaptureChannel = null
        super.onDestroy()
    }

    private fun handleIncomingIntent(incoming: Intent?) {
        if (incoming == null) return
        val uri: Uri? = when (incoming.action) {
            Intent.ACTION_SEND -> extractSendStreamUri(incoming)
            Intent.ACTION_VIEW -> {
                val data = incoming.data
                if (data != null && (data.scheme == "content" || data.scheme == "file")) {
                    data
                } else {
                    null
                }
            }
            else -> null
        }
        if (uri == null) return

        val copied = AutoCaptureStore.copySharedUriToCache(applicationContext, uri) ?: return
        val channel = autoCaptureChannel
        if (channel != null) {
            runOnUiThread {
                channel.invokeMethod(
                    "onSharedBillFile",
                    mapOf("path" to copied.path, "name" to copied.name),
                )
            }
        } else {
            pendingSharedFile = copied
        }
    }

    @Suppress("DEPRECATION")
    private fun extractSendStreamUri(intent: Intent): Uri? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }
    }

    private fun isNotificationListenerEnabled(): Boolean {
        val enabledListeners = Settings.Secure.getString(
            contentResolver,
            "enabled_notification_listeners",
        ) ?: return false
        val expected = ComponentName(this, SureNotificationListenerService::class.java)
        return enabledListeners.split(':').any { raw ->
            val component = ComponentName.unflattenFromString(raw)
            component != null &&
                component.packageName == expected.packageName &&
                component.className == expected.className
        }
    }
}
