package com.calyxchat.calyx_chat

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Build
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private val requestCodeCallPermissions = 4102

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "calyxchat/permissions"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "requestCallPermissions" -> {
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
                }
                "setKeepScreenOn" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                        }
                    }
                    result.success(true)
                }
                "setSpeakerMode" -> {
                    val speakerOn = call.argument<Boolean>("speaker") ?: false
                    try {
                        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            val devices = audioManager.availableCommunicationDevices
                            val target = if (speakerOn) {
                                devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
                            } else {
                                devices.firstOrNull {
                                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                                        it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                                        it.type == AudioDeviceInfo.TYPE_USB_HEADSET ||
                                        it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                                        it.type == AudioDeviceInfo.TYPE_BLE_HEADSET
                                } ?: devices.firstOrNull {
                                    it.type == AudioDeviceInfo.TYPE_BUILTIN_EARPIECE
                                }
                            }
                            if (target != null) {
                                audioManager.setCommunicationDevice(target)
                            }
                        } else {
                            @Suppress("DEPRECATION")
                            audioManager.isSpeakerphoneOn = speakerOn
                        }
                        if (speakerOn) {
                            val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_VOICE_CALL)
                            val curVol = audioManager.getStreamVolume(AudioManager.STREAM_VOICE_CALL)
                            if (curVol < (maxVol * 0.85).toInt()) {
                                audioManager.setStreamVolume(
                                    AudioManager.STREAM_VOICE_CALL,
                                    maxVol,
                                    0
                                )
                            }
                        }
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "resetAudioMode" -> {
                    try {
                        val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            audioManager.clearCommunicationDevice()
                        } else {
                            @Suppress("DEPRECATION")
                            audioManager.isSpeakerphoneOn = false
                        }
                        audioManager.mode = AudioManager.MODE_NORMAL
                    } catch (_: Exception) {}
                    result.success(true)
                }
                else -> result.notImplemented()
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
