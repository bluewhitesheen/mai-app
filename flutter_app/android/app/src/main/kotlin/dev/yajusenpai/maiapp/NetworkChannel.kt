package dev.yajusenpai.maiapp

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * 回報目前用哪種網路：`wifi`（含有線）、`mobile`、`none`。分不出來時當成 `mobile`，
 * 不會誤用行動數據。開 VPN 時看的是底下實際的網路，所以不用「是否計量」判斷
 * （VPN 預設都算計量）。Dart 端見 lib/providers/network_provider.dart。
 */
class NetworkChannel(
    context: Context,
    messenger: BinaryMessenger,
) {
    private val manager = context.getSystemService(ConnectivityManager::class.java)
    private val channel = MethodChannel(messenger, "dev.yajusenpai.maiapp/network")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "kind") result.success(kind()) else result.notImplemented()
        }
    }

    private fun kind(): String {
        val network = manager.getNetworkCapabilities(manager.activeNetwork) ?: return "none"
        return when {
            network.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> "mobile"
            network.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) ||
                network.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> "wifi"
            else -> "mobile"
        }
    }

    fun close() = channel.setMethodCallHandler(null)
}
