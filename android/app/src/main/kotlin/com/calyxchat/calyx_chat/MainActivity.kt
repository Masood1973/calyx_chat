package com.calyxchat.calyx_chat

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val requestCodeCallPermissions = 4102

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "calyxchat/permissions"
        ).setMethodCallHandler { call, result ->
            if (call.method == "requestCallPermissions") {
                val needVideo = call.argument<Boolean>("video") ?: false
                val needed = mutableListOf(Manifest.permission.RECORD_AUDIO)
                if (needVideo) {
                    needed.add(Manifest.permission.CAMERA)
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    needed.add(Manifest.permission.BLUETOOTH_CONNECT)
                }
                val missing = needed.filter {
                    ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
                }
                if (missing.isEmpty()) {
                    result.success(true)
                } else {
                    pendingPermissionResult?.success(false)
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        missing.toTypedArray(),
                        requestCodeCallPermissions
                    )
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == requestCodeCallPermissions) {
            val res = pendingPermissionResult
            pendingPermissionResult = null
            if (res != null) {
                val audioOk = ContextCompat.checkSelfPermission(
                    this,
                    Manifest.permission.RECORD_AUDIO
                ) == PackageManager.PERMISSION_GRANTED
                res.success(audioOk)
            }
        }
    }
}
