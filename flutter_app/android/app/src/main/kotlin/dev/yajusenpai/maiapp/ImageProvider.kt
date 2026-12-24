package dev.yajusenpai.maiapp

import androidx.core.content.FileProvider

/**
 * 讓使用者選的 app 讀得到要分享的圖片。只開放 cacheDir/shared_images/。
 *
 * 用自己的子類別而不是直接在 manifest 寫 FileProvider，套件也宣告 FileProvider 時才不會
 * 衝突：https://developer.android.com/reference/androidx/core/content/FileProvider
 */
class ImageProvider : FileProvider(R.xml.image_provider_paths)
