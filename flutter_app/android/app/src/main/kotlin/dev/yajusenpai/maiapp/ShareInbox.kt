package dev.yajusenpai.maiapp

import android.content.Context
import java.io.File
import java.io.IOException
import java.io.InputStream

/**
 * 別的 app 分享進來、還沒被 Dart 取走的那一份檔案。
 *
 * [ShareReceiverActivity] 放進來，[ShareChannel] 取走。只留一份，後分享的蓋掉先分享的。
 *
 * 存在 cacheDir/share_inbox/：
 * - `incoming-*.tmp`：正在複製，還不完整
 * - `inbox.bin`：收完了，等 Dart 來取。放成檔案，process 被系統收掉也還在。
 * - `taken-*.bin`：Dart 取走了，由 Dart 讀完刪除
 *
 * 裡面有玩家名稱和成績。cacheDir 不會被備份，寫了 include 也一樣，所以備份規則不用另外排除：
 * https://developer.android.com/identity/data/autobackup#Files
 *
 * 除了 [copy]，其他都只在主執行緒呼叫，所以不用鎖。
 */
class ShareInbox(private val directory: File) {
    /** [code] 是傳給 Dart 的字串，要跟 lib/data/import/share_inbox.dart 一致。 */
    enum class Failure(val code: String) {
        NOT_FILE("notFile"),
        TOO_BIG("tooBig"),
        READ_FAILED("readFailed"),
    }

    sealed interface Item

    data class Taken(val file: File) : Item

    data class Failed(val failure: Failure) : Item

    /** 放進新東西時呼叫。app 的畫面沒開時是 null。 */
    var onArrival: (() -> Unit)? = null

    private val inbox = File(directory, "inbox.bin")
    private var failure: Failure? = null
    private var lastTicket = 0L
    private var lastStored = 0L

    init {
        // 每個 process 只建立一次，這時候還沒有人在用，其他檔案都是上個 process 留下的
        directory.listFiles()?.forEach { if (it != inbox) it.delete() }
    }

    /** 分享進來的順序。先分享的如果比較慢收完，不可以蓋掉後分享的。 */
    fun nextTicket(): Long = ++lastTicket

    fun incomingFile(ticket: Long) = File(directory, "incoming-$ticket.tmp")

    /**
     * 把 [input] 寫進 [target]，成功回 null。可以在背景執行緒呼叫。
     *
     * [isCancelled] 變成 true 就停，回 [Failure.READ_FAILED]。沒成功時 [target] 由呼叫者刪。
     */
    @Throws(IOException::class)
    fun copy(
        input: InputStream,
        target: File,
        isCancelled: () -> Boolean,
    ): Failure? {
        directory.mkdirs()
        target.outputStream().use { output ->
            val buffer = ByteArray(64 * 1024)
            var total = 0L
            while (true) {
                if (isCancelled()) return Failure.READ_FAILED
                val count = input.read(buffer)
                if (count < 0) return null
                total += count
                if (total > MAX_BYTES) return Failure.TOO_BIG
                output.write(buffer, 0, count)
            }
        }
    }

    /** [incoming] 收完了，改名成正式的檔案。 */
    fun store(
        ticket: Long,
        incoming: File,
    ) {
        if (ticket < lastStored) {
            incoming.delete()
            return
        }
        // Android 的 rename 會直接蓋掉舊檔
        if (!incoming.renameTo(inbox)) {
            incoming.delete()
            fail(ticket, Failure.READ_FAILED)
            return
        }
        lastStored = ticket
        failure = null
        onArrival?.invoke()
    }

    fun fail(
        ticket: Long,
        reason: Failure,
    ) {
        if (ticket < lastStored) return
        lastStored = ticket
        inbox.delete()
        failure = reason
        onArrival?.invoke()
    }

    /** 取走。同一份只會給一次，沒有新的就回 null。 */
    fun take(): Item? {
        failure?.let {
            failure = null
            return Failed(it)
        }
        if (!inbox.exists()) return null
        // 換一個不重複的檔名，Dart 還在讀的時候又收到新的也不會互相影響
        val taken = File(directory, "taken-${System.nanoTime()}.bin")
        if (inbox.renameTo(taken)) return Taken(taken)
        inbox.delete()
        return Failed(Failure.READ_FAILED)
    }

    companion object {
        /** 壓縮檔的上限。推估的匯出檔是 0.3～0.5 MB。 */
        const val MAX_BYTES = 8L * 1024 * 1024

        private var instance: ShareInbox? = null

        /** 整個 process 共用一個。只在主執行緒呼叫。 */
        fun of(context: Context): ShareInbox =
            instance ?: ShareInbox(File(context.applicationContext.cacheDir, "share_inbox"))
                .also { instance = it }
    }
}
