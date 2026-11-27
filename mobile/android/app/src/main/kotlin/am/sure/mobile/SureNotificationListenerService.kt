package am.sure.mobile

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Offline Android NotificationListenerService capturing WeChat Pay and
 * mainstream Chinese bank transaction notifications locally without ever
 * sending data off-device.
 */
class SureNotificationListenerService : NotificationListenerService() {

    companion object {
        private const val WECHAT_PACKAGE = "com.tencent.mm"

        private val BANK_AND_SMS_PACKAGES = setOf(
            // Mainstream CN banking apps
            "cmb.pb",
            "com.icbc",
            "com.chinamworld.main",
            "com.android.bankabc",
            "com.chinamworld.bocmbci",
            "com.bankcomm.Bankcomm",
            "com.yitong.mbank.psbc",
            "com.ecitic.bank.mobile",
            "com.cebbank.mobile.cemb",
            "com.pingan.paces.ccms",
            "cn.com.spdb.mobilebank.per",
            "com.cib.cibmb",
            "cn.com.cmbc.newmbank",
            "com.cgbchina.xpt",
            // System SMS apps (receive bank debit/credit SMS notifications)
            "com.android.mms",
            "com.google.android.apps.messaging",
            "com.huawei.message",
            "com.hihonor.mms",
            "com.miui.mms",
            "com.samsung.android.messaging",
            "com.oppo.mms",
            "com.coloros.mms",
            "com.vivo.message",
        )

        private val PAYMENT_KEYWORDS = listOf(
            "微信支付",
            "支付凭证",
            "付款",
            "已支付",
            "收款",
            "零钱",
            "消费",
            "支出",
            "收入",
            "入账",
            "转入",
            "转出",
            "退款",
            "退回",
            "扣款",
            "动账",
            "人民币",
            "CNY",
            "¥",
            "￥",
        )

        @Volatile
        var onLiveNotification: (() -> Unit)? = null
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null) return
        val pkg = sbn.packageName ?: return
        val config = AutoCaptureStore.readConfig(applicationContext)
        if (!config.enabled) return

        val isWechat = pkg == WECHAT_PACKAGE
        val isBankOrSms = pkg in BANK_AND_SMS_PACKAGES
        if (isWechat && !config.captureWechat) return
        if (isBankOrSms && !config.captureBank) return
        if (!isWechat && !isBankOrSms) return

        val extras = sbn.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)?.toString()?.trim().orEmpty()
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)?.toString()?.trim().orEmpty()
        val shortText = extras.getCharSequence(Notification.EXTRA_TEXT)?.toString()?.trim().orEmpty()
        val body = if (bigText.length >= shortText.length) bigText else shortText
        if (title.isEmpty() && body.isEmpty()) return

        val combined = "$title $body"
        if (!looksLikeTransactionNotification(combined)) {
            return
        }

        val appLabel = resolveAppLabel(pkg)
        AutoCaptureStore.appendNotification(
            context = applicationContext,
            packageName = pkg,
            appLabel = appLabel,
            title = title,
            text = body,
            postTimeMs = sbn.postTime,
        )
        onLiveNotification?.invoke()
    }

    private fun looksLikeTransactionNotification(text: String): Boolean {
        if (!text.any { it.isDigit() }) return false
        return PAYMENT_KEYWORDS.any { keyword -> text.contains(keyword, ignoreCase = true) }
    }

    private fun resolveAppLabel(pkg: String): String {
        return try {
            val info = applicationContext.packageManager.getApplicationInfo(pkg, 0)
            applicationContext.packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            pkg
        }
    }
}
