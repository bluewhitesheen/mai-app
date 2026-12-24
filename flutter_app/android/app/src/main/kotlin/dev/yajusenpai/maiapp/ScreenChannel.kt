package dev.yajusenpai.maiapp

import android.app.Activity
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 同步、補抓遊玩次數時讓螢幕保持開啟，只在 app 顯示在畫面上時有效，不用權限。
 * Dart 端見 lib/providers/screen_provider.dart。
 */
class ScreenChannel(
    activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "dev.yajusenpai.maiapp/screen")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "keepOn") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            if (call.arguments == true) {
                activity.window.addFlags(flag)
            } else {
                activity.window.clearFlags(flag)
            }
            result.success(null)
        }
    }

    fun close() = channel.setMethodCallHandler(null)
}
