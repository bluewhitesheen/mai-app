package dev.yajusenpai.maiapp

import android.app.Activity
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.annotation.RequiresApi
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/**
 * 分享圖片、存到相簿。Dart 端先把 PNG 寫進 cacheDir/shared_images/，這裡只收路徑，
 * 見 lib/data/share/image_export.dart。
 *
 * 存到相簿只支援 Android 10（API 29）以上：寫入自己的圖片不用任何權限。更舊的版本要
 * WRITE_EXTERNAL_STORAGE，所以只提供分享。
 * https://developer.android.com/training/data-storage/shared/media#storage-permission
 */
class ImageExportChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "dev.yajusenpai.maiapp/image_export")
    private val mainThread = Handler(Looper.getMainLooper())

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "support" -> result.success(mapOf("share" to true, "save" to canSave()))
                "share" -> result.success(share(call))
                "save" -> save(call, result)
                else -> result.notImplemented()
            }
        }
    }

    fun close() = channel.setMethodCallHandler(null)

    private fun fileOf(call: MethodCall) = File(call.argument<String>("path")!!)

    private fun share(call: MethodCall): Boolean =
        try {
            val files = call.argument<List<String>>("paths")?.map(::File) ?: listOf(fileOf(call))
            val uris =
                files.mapTo(ArrayList()) {
                    FileProvider.getUriForFile(activity, "${activity.packageName}.images", it)
                }
            val send =
                if (uris.size == 1) {
                    Intent(Intent.ACTION_SEND).putExtra(Intent.EXTRA_STREAM, uris.single())
                } else {
                    Intent(Intent.ACTION_SEND_MULTIPLE).putParcelableArrayListExtra(Intent.EXTRA_STREAM, uris)
                }
            // ClipData 裡的每張圖都要給接收方讀取權限。
            send.clipData = ClipData.newRawUri(null, uris.first()).apply {
                uris.drop(1).forEach { addItem(ClipData.Item(it)) }
            }
            send.setType(PNG).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            activity.startActivity(Intent.createChooser(send, null))
            true
        } catch (_: RuntimeException) {
            // 路徑不在開放的資料夾（IllegalArgumentException）、選單打不開
            false
        }

    private fun save(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(false)
            return
        }
        val file = fileOf(call)
        val name = call.argument<String>("name")!!
        val context = activity.applicationContext
        // 有幾 MB，不能卡住主執行緒；結果要回主執行緒送
        thread(name = "image-export") {
            val saved =
                try {
                    insert(context, file, name)
                    true
                } catch (_: Exception) {
                    // 空間不夠，或廠商改過的 MediaStore 丟出其他例外
                    false
                }
            mainThread.post { result.success(saved) }
        }
    }

    /** 寫進 Pictures/mai-app。寫完之前其他 app 看不到（IS_PENDING）。 */
    @RequiresApi(Build.VERSION_CODES.Q)
    private fun insert(
        context: Context,
        file: File,
        name: String,
    ) {
        val resolver = context.contentResolver
        val values =
            ContentValues().apply {
                // 同名的檔案系統會自動加編號，不會蓋掉
                put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                put(MediaStore.MediaColumns.MIME_TYPE, PNG)
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_PICTURES}/$ALBUM",
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
        val images = MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri: Uri = resolver.insert(images, values) ?: throw IOException("insert failed")
        try {
            val output = resolver.openOutputStream(uri) ?: throw IOException("open failed")
            output.use { out -> file.inputStream().use { it.copyTo(out) } }
            val done = ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }
            if (resolver.update(uri, done, null, null) != 1) throw IOException("publish failed")
        } catch (e: Exception) {
            // 不要留下寫到一半的
            resolver.delete(uri, null, null)
            throw e
        }
    }

    private fun canSave() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q

    private companion object {
        const val PNG = "image/png"

        /** 相簿名稱，預覽頁的提示也寫這個 */
        const val ALBUM = "mai-app"
    }
}
