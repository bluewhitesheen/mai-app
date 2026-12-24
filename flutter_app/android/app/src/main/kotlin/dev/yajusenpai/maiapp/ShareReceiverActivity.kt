package dev.yajusenpai.maiapp

import android.app.Activity
import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.Parcelable
import kotlin.concurrent.thread

/**
 * 接收別的 app 分享來的檔案（ACTION_SEND、text/plain），放進 [ShareInbox]，
 * 再把 [MainActivity] 叫到前面。自己沒有畫面，做完就結束。
 *
 * 為什麼不讓 MainActivity 直接收：Chrome 的 intent 帶 NEW_TASK、NEW_DOCUMENT、
 * MULTIPLE_TASK，系統每次都會開一個新的 task 和一份新的 Activity。MainActivity 多一份，
 * 就會有兩個 Flutter 引擎開同一個資料庫。所以讓這個很輕的 Activity 去當「新的那一份」。
 *
 * 任何 app 都能叫起這裡，intent 的內容一律不信任。
 */
class ShareReceiverActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())

    /** 已經有結果，或 Activity 被關掉了。只在主執行緒寫，背景執行緒會讀。 */
    @Volatile
    private var done = false

    private var timeout: Runnable? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val inbox = ShareInbox.of(this)
        val ticket = inbox.nextTicket()

        val uri = sharedFileUri()
        if (uri == null) {
            complete { inbox.fail(ticket, ShareInbox.Failure.NOT_FILE) }
            return
        }

        // 讀檔權限跟著這個 Activity，要複製完才能結束。對方的 provider 可能很慢或卡住，
        // 所以在背景執行緒讀，並設時限。
        val onTimeout =
            Runnable { complete { inbox.fail(ticket, ShareInbox.Failure.READ_FAILED) } }
        timeout = onTimeout
        handler.postDelayed(onTimeout, TIMEOUT_MS)
        val incoming = inbox.incomingFile(ticket)
        val resolver = applicationContext.contentResolver
        thread(name = "share-receiver", isDaemon = true) {
            // 對方的 provider 可以丟任何例外過來，不能讓 app 閃退
            val failure =
                try {
                    val input = resolver.openInputStream(uri)
                    if (input == null) {
                        ShareInbox.Failure.READ_FAILED
                    } else {
                        input.use { inbox.copy(it, incoming) { done } }
                    }
                } catch (_: Exception) {
                    ShareInbox.Failure.READ_FAILED
                }
            handler.post {
                if (done || failure != null) incoming.delete()
                complete {
                    if (failure == null) {
                        inbox.store(ticket, incoming)
                    } else {
                        inbox.fail(ticket, failure)
                    }
                }
            }
        }
    }

    override fun onDestroy() {
        // 玩家按返回，或系統重建這個 Activity（重建後會從頭再收一次）
        done = true
        timeout?.let(handler::removeCallbacks)
        super.onDestroy()
    }

    /** 做 [deliver]，然後打開 app。只有第一次呼叫有效。 */
    private fun complete(deliver: () -> Unit) {
        if (done) return
        done = true
        // 先放好再開 app：app 沒開的時候，Dart 啟動後自己會來取
        deliver()
        startActivity(openAppIntent())
        // 這個 task 只有自己，連同最近使用的 app 清單一起移除
        finishAndRemoveTask()
    }

    /**
     * 打開 app，已經有一份 MainActivity 就用那一份。
     *
     * 內容跟桌面圖示一樣（MAIN＋LAUNCHER＋NEW_TASK），所以找得到桌面開的那個 task；
     * 反過來先從分享打開，之後點桌面圖示也會回到同一個。依據（AOSP android16-release）：
     * - RootWindowContainer.FindTaskResult.test：先比對 task 的 realActivity 是不是
     *   MainActivity，taskAffinity 是空字串也找得到。
     * - ActivityStarter.complyActivityFlags：有 CLEAR_TOP 時，把 MainActivity 上面的
     *   Activity 關掉，再呼叫 onNewIntent。
     * - Task.clearTopActivities：MainActivity 是 singleTop，不會被關掉重開。
     * 文件：https://developer.android.com/reference/android/content/Intent#FLAG_ACTIVITY_CLEAR_TOP
     */
    private fun openAppIntent() =
        Intent(this, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN)
            .addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)

    /** 分享來的檔案。只有文字、不是 content://、或指向自己 app 的都回 null。 */
    private fun sharedFileUri(): Uri? {
        if (intent?.action != Intent.ACTION_SEND) return null
        val uri = streamExtra() ?: return null
        // file:// 會用 mai-app 自己的權限去開，別的 app 就能叫我們讀自己的私人檔案
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        // 工作資料夾等其他使用者的 Uri 是 content://10@authority/...
        val authority = uri.authority?.substringAfterLast('@')
        if (authority.isNullOrEmpty()) return null
        // 自己的 provider 也一樣不能讀。找不到（null）的是別的 app，只是系統不讓我們看到。
        val provider = packageManager.resolveContentProvider(authority, 0)
        return uri.takeIf { provider?.packageName != packageName }
    }

    private fun streamExtra(): Uri? =
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                // 指定型別的版本在 API 33 有 bug，34 才修好（androidx 的 IntentCompat 也這樣分）
                @Suppress("DEPRECATION")
                intent.getParcelableExtra<Parcelable>(Intent.EXTRA_STREAM) as? Uri
            }
        } catch (_: RuntimeException) {
            // extras 裡有這個 app 不認得的類別，整包解不開
            null
        }

    private companion object {
        const val TIMEOUT_MS = 15_000L
    }
}
