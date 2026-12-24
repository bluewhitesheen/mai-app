package dev.yajusenpai.maiapp

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 「在 Chrome 匯出」用到的原生功能：取走分享來的檔案、用 Chrome 打開官網。
 * Dart 端和回傳格式見 lib/data/import/share_inbox.dart。
 */
class ShareChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val inbox = ShareInbox.of(activity)
    private val channel = MethodChannel(messenger, "dev.yajusenpai.maiapp/share")
    private val onArrival: () -> Unit = { channel.invokeMethod("sharedArrived", null) }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "takeShared" -> result.success(takeShared())
                "openOfficialSite" -> result.success(openOfficialSite(call.argument<Any>("url")))
                else -> result.notImplemented()
            }
        }
        inbox.onArrival = onArrival
    }

    fun close() {
        channel.setMethodCallHandler(null)
        // 新的 MainActivity 可能已經接手了，不要拿掉它的
        if (inbox.onArrival === onArrival) inbox.onArrival = null
    }

    private fun takeShared(): Map<String, String>? =
        when (val item = inbox.take()) {
            null -> null
            is ShareInbox.Taken -> mapOf("path" to item.file.path)
            is ShareInbox.Failed -> mapOf("error" to item.failure.code)
        }

    private fun openOfficialSite(url: Any?): Boolean {
        if (url !is String || OFFICIAL_SITES.none { url.startsWith(it) }) return false
        val view =
            Intent(Intent.ACTION_VIEW, Uri.parse(url))
                .addCategory(Intent.CATEGORY_BROWSABLE)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        // 書籤是照 Chrome 做的，所以優先用 Chrome；沒裝或停用時用預設瀏覽器。
        // 直接開就好，不用在 manifest 加 <queries>：
        // https://developer.android.com/training/package-visibility/automatic
        return start(Intent(view).setPackage(CHROME)) || start(view)
    }

    private fun start(intent: Intent): Boolean =
        try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }

    private companion object {
        const val CHROME = "com.android.chrome"

        // 最後的斜線不能少，不然 https://maimaidx.jp.example.com 也會過
        val OFFICIAL_SITES = listOf("https://maimaidx-eng.com/", "https://maimaidx.jp/")
    }
}
