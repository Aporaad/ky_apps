package com.alkaboudy.app

import android.Manifest
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import android.content.pm.PackageManager
import android.net.wifi.WifiManager
import android.net.wifi.p2p.WifiP2pDevice
import android.net.wifi.p2p.WifiP2pManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

// استخدام FlutterFragmentActivity لدعم المصادقة البيومترية (local_auth)
// FlutterFragmentActivity is required for local_auth biometric prompts.
//
// قناة أصلية صغيرة لطباعة البلوتوث (SPP) وكشف Wi-Fi Direct — بلا حزم إضافية.
// A small native channel for Bluetooth SPP printing and Wi-Fi Direct discovery
// without extra packages.
class MainActivity : FlutterFragmentActivity() {
    private val channelName = "ky_apps/thermal_printer"
    private val sppUuid: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "ensureBluetoothPermissions" -> {
                        val needed = buildList {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                add(Manifest.permission.BLUETOOTH_CONNECT)
                                add(Manifest.permission.BLUETOOTH_SCAN)
                            } else {
                                add(Manifest.permission.ACCESS_FINE_LOCATION)
                            }
                        }
                        requestPermissionsIfNeeded(needed, result)
                    }
                    "ensureWifiDirectPermissions" -> {
                        val needed = buildList {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                add(Manifest.permission.NEARBY_WIFI_DEVICES)
                            } else {
                                add(Manifest.permission.ACCESS_FINE_LOCATION)
                            }
                        }
                        requestPermissionsIfNeeded(needed, result)
                    }
                    "bluetoothPairedDevices" -> {
                        try {
                            val adapter = BluetoothAdapter.getDefaultAdapter()
                            if (adapter == null || !adapter.isEnabled) {
                                result.success(emptyList<Map<String, String>>())
                                return@setMethodCallHandler
                            }
                            val bonded: Set<BluetoothDevice>? = adapter.bondedDevices
                            val list = bonded?.map {
                                val majorClass = it.bluetoothClass?.majorDeviceClass ?: -1
                                mapOf(
                                    "name" to (it.name ?: it.address),
                                    "address" to it.address,
                                    "isPrinter" to (majorClass == BluetoothClass.Device.Major.IMAGING)
                                )
                            } ?: emptyList()
                            result.success(list)
                        } catch (e: SecurityException) {
                            result.error("PERMISSION_DENIED", "يلزم إذن البلوتوث", e.message)
                        } catch (e: Exception) {
                            result.error("BT_LIST_ERROR", e.message, null)
                        }
                    }
                    "bluetoothPrint" -> {
                        val address = call.argument<String>("address")
                        val bytes = call.argument<ByteArray>("bytes")
                        val timeoutMs = call.argument<Number>("timeoutMs")?.toLong() ?: 10000L
                        if (address.isNullOrBlank() || bytes == null) {
                            result.error("BAD_ARGS", "عنوان أو بيانات ناقصة", null)
                            return@setMethodCallHandler
                        }
                        executor.execute {
                            try {
                                val adapter = BluetoothAdapter.getDefaultAdapter()
                                if (adapter == null || !adapter.isEnabled) {
                                    throw IllegalStateException("البلوتوث متوقف")
                                }
                                val device = adapter.getRemoteDevice(address)
                                val socket = device.createRfcommSocketToServiceRecord(sppUuid)
                                try {
                                    socket.connect()
                                    val out: OutputStream = socket.outputStream
                                    var offset = 0
                                    val chunk = 2048
                                    while (offset < bytes.size) {
                                        val end = minOf(offset + chunk, bytes.size)
                                        out.write(bytes, offset, end - offset)
                                        out.flush()
                                        offset = end
                                        Thread.sleep(15)
                                    }
                                    out.flush()
                                } finally {
                                    try {
                                        socket.close()
                                    } catch (_: Exception) {
                                    }
                                }
                                mainHandler.post { result.success(null) }
                            } catch (e: SecurityException) {
                                mainHandler.post {
                                    result.error("PERMISSION_DENIED", "إذن البلوتوث مرفوض", e.message)
                                }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error("BT_PRINT_ERROR", e.message ?: "تعذّر الاتصال بالطابعة", null)
                                }
                            }
                        }
                    }
                    "wifiDirectDiscover" -> discoverWifiDirect(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestPermissionsIfNeeded(permissions: List<String>, result: MethodChannel.Result) {
        val missing = permissions.filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(true)
            return
        }
        if (pendingPermissionResult != null) {
            result.error("BUSY", "طلب إذن آخر قيد التنفيذ", null)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQUEST_CODE_PRINT_PERMISSIONS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE_PRINT_PERMISSIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun discoverWifiDirect(result: MethodChannel.Result) {
        try {
            val manager = getSystemService(WIFI_P2P_SERVICE) as? WifiP2pManager
            if (manager == null) {
                result.success(emptyList<Map<String, String>>())
                return
            }
            val channel = manager.initialize(this, Looper.getMainLooper()) {}
            if (channel == null) {
                result.success(emptyList<Map<String, String>>())
                return
            }
            val wifiManager = applicationContext.getSystemService(WIFI_SERVICE) as? WifiManager
            if (wifiManager == null || !wifiManager.isWifiEnabled) {
                result.success(emptyList<Map<String, String>>())
                return
            }
            manager.discoverPeers(channel, object : WifiP2pManager.ActionListener {
                override fun onSuccess() {
                    // ننتظر لحظات ثم نطلب القائمة / give discovery a moment, then read peers.
                    mainHandler.postDelayed({
                        manager.requestPeers(channel) { peers ->
                            val list = peers.deviceList.map { device ->
                                // الجهاز المتصل هو مالك المجموعة افتراضياً بعنوان 192.168.49.1
                                // A connected device is treated as the group owner at 192.168.49.1.
                                val isGroupOwner = device.status == WifiP2pDevice.CONNECTED
                                mapOf(
                                    "name" to (device.deviceName ?: device.deviceAddress),
                                    "address" to device.deviceAddress,
                                    "ip" to if (isGroupOwner) "192.168.49.1" else ""
                                )
                            }
                            result.success(list)
                        }
                    }, 2500)
                }

                override fun onFailure(reason: Int) {
                    result.error("WIFI_DIRECT_ERROR", "تعذّر بدء البحث: $reason", null)
                }
            })
        } catch (e: SecurityException) {
            result.error("PERMISSION_DENIED", "إذن Wi-Fi Direct مرفوض", e.message)
        } catch (e: Exception) {
            result.error("WIFI_DIRECT_ERROR", e.message ?: "Wi-Fi Direct غير مدعوم", null)
        }
    }

    companion object {
        private const val REQUEST_CODE_PRINT_PERMISSIONS = 9100
    }
}
