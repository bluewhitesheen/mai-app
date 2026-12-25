package dev.yajusenpai.maiapp

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 附近機廳用到的原生功能：取一次目前位置、用地圖打開一間店。
 * 位置只回傳給 Dart 算距離，不存也不上傳。Dart 端見 lib/providers/location_provider.dart。
 */
class LocationChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private val channel = MethodChannel(messenger, "dev.yajusenpai.maiapp/location")
    private val manager = activity.getSystemService(Context.LOCATION_SERVICE) as LocationManager
    private val handler = Handler(Looper.getMainLooper())

    /** 還沒回覆的那次要求；一次只處理一個。 */
    private var pending: MethodChannel.Result? = null
    private var listener: LocationListener? = null
    private val onTimeout = Runnable { fail("unavailable") }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "current" -> current(result)
                "openMap" -> result.success(openMap(call.arguments))
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        channel.setMethodCallHandler(null)
        fail("unavailable")
    }

    private fun current(result: MethodChannel.Result) {
        if (pending != null) {
            result.error("busy", null, null)
            return
        }
        pending = result
        if (granted(COARSE)) {
            locate()
        } else {
            // 兩個一起要，系統才會讓使用者選「精確」或「大概」位置
            activity.requestPermissions(arrayOf(FINE, COARSE), REQUEST_CODE)
        }
    }

    /** 由 MainActivity 轉過來。不是這裡要的權限就不處理。 */
    fun onPermissionsResult(requestCode: Int) {
        if (requestCode != REQUEST_CODE || pending == null) return
        if (granted(COARSE)) locate() else fail("denied")
    }

    @SuppressLint("MissingPermission")
    private fun locate() {
        val providers = usableProviders()
        if (providers.isEmpty()) {
            fail("disabled")
            return
        }
        try {
            val recent =
                providers
                    .mapNotNull { manager.getLastKnownLocation(it) }
                    .filter { System.currentTimeMillis() - it.time in 0..RECENT_MS }
                    .minByOrNull { it.accuracy }
            if (recent != null) {
                succeed(recent)
                return
            }
            // 舊版 Android 沒有預設實作，四個方法都要寫，不然會丟 AbstractMethodError
            val listener =
                object : LocationListener {
                    override fun onLocationChanged(location: Location) = succeed(location)

                    override fun onProviderEnabled(provider: String) = Unit

                    override fun onProviderDisabled(provider: String) = Unit

                    @Deprecated("Deprecated in Java")
                    override fun onStatusChanged(
                        provider: String?,
                        status: Int,
                        extras: Bundle?,
                    ) = Unit
                }
            this.listener = listener
            handler.postDelayed(onTimeout, TIMEOUT_MS)
            for (provider in providers) {
                manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
            }
        } catch (_: SecurityException) {
            fail("denied")
        }
    }

    private fun usableProviders(): List<String> =
        buildList {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) add(LocationManager.FUSED_PROVIDER)
            add(LocationManager.NETWORK_PROVIDER)
            // 只給大概位置時不能用 GPS
            if (granted(FINE)) add(LocationManager.GPS_PROVIDER)
        }.filter { it in manager.allProviders && manager.isProviderEnabled(it) }

    private fun succeed(location: Location) =
        finish { it.success(mapOf("lat" to location.latitude, "lng" to location.longitude)) }

    private fun fail(code: String) = finish { it.error(code, null, null) }

    /** 停止定位並回覆。已經回覆過就什麼都不做。 */
    private fun finish(reply: (MethodChannel.Result) -> Unit) {
        handler.removeCallbacks(onTimeout)
        listener?.let(manager::removeUpdates)
        listener = null
        val result = pending ?: return
        pending = null
        reply(result)
    }

    private fun granted(permission: String) =
        activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun openMap(url: Any?): Boolean {
        if (url !is String || !url.startsWith(MAPS)) return false
        return try {
            activity.startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    private companion object {
        const val FINE = Manifest.permission.ACCESS_FINE_LOCATION
        const val COARSE = Manifest.permission.ACCESS_COARSE_LOCATION
        const val REQUEST_CODE = 3601
        const val RECENT_MS = 2 * 60 * 1000L
        const val TIMEOUT_MS = 15_000L
        const val MAPS = "https://www.google.com/maps/"
    }
}
