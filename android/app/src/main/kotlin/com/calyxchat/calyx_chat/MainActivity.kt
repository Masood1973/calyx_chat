package com.calyxchat.calyx_chat

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Looper
import android.provider.CalendarContract
import android.provider.ContactsContract
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingMediaResult: MethodChannel.Result? = null
    private var pendingMediaAction: String? = null
    private var pendingCameraFile: File? = null

    private val requestCodeCallPermissions = 4102
    private val requestCodeMediaPerm = 4103
    private val requestCodeLocationPerm = 4104
    private val requestCodeContactsPerm = 4105

    private val requestCodePickGallery = 4201
    private val requestCodeCaptureCamera = 4202
    private val requestCodePickDocument = 4203
    private val requestCodePickAudio = 4204
    private val requestCodePickContact = 4205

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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "calyxchat/media"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickGallery" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "pickGallery"
                    val intent = Intent(Intent.ACTION_PICK, MediaStore.Images.Media.EXTERNAL_CONTENT_URI).apply {
                        type = "image/* video/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*"))
                    }
                    try {
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, requestCodePickGallery)
                    } catch (_: Exception) {
                        val fallback = Intent(Intent.ACTION_GET_CONTENT).apply {
                            type = "*/*"
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/*", "video/*"))
                            addCategory(Intent.CATEGORY_OPENABLE)
                        }
                        @Suppress("DEPRECATION")
                        startActivityForResult(Intent.createChooser(fallback, "Select from Gallery"), requestCodePickGallery)
                    }
                }
                "captureCamera" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "captureCamera"
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.CAMERA), requestCodeMediaPerm)
                    } else {
                        launchCamera()
                    }
                }
                "pickDocument" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "pickDocument"
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, requestCodePickDocument)
                }
                "pickAudio" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "pickAudio"
                    val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.READ_MEDIA_AUDIO
                    } else {
                        Manifest.permission.READ_EXTERNAL_STORAGE
                    }
                    if (ContextCompat.checkSelfPermission(this, perm) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(perm), requestCodeMediaPerm)
                    } else {
                        launchAudioPicker()
                    }
                }
                "getCurrentLocation" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "getCurrentLocation"
                    val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    val coarse = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
                    if (!fine && !coarse) {
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                            requestCodeLocationPerm
                        )
                    } else {
                        fetchLocation()
                    }
                }
                "pickPhoneContact" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "pickPhoneContact"
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_CONTACTS), requestCodeContactsPerm)
                    } else {
                        launchContactPicker()
                    }
                }
                "getAllPhoneContacts" -> {
                    pendingMediaResult?.success(null)
                    pendingMediaResult = result
                    pendingMediaAction = "getAllPhoneContacts"
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.READ_CONTACTS), requestCodeContactsPerm)
                    } else {
                        fetchAllPhoneContacts()
                    }
                }
                "addCalendarEvent" -> {
                    val title = call.argument<String>("title") ?: "CalyxChat Event"
                    val location = call.argument<String>("location") ?: ""
                    val description = call.argument<String>("description") ?: ""
                    val beginMillis = call.argument<Number>("beginMillis")?.toLong() ?: (System.currentTimeMillis() + 3600_000L)
                    val endMillis = call.argument<Number>("endMillis")?.toLong() ?: (beginMillis + 3600_000L)
                    val intent = Intent(Intent.ACTION_INSERT).apply {
                        data = CalendarContract.Events.CONTENT_URI
                        putExtra(CalendarContract.Events.TITLE, title)
                        if (location.isNotEmpty()) putExtra(CalendarContract.Events.EVENT_LOCATION, location)
                        if (description.isNotEmpty()) putExtra(CalendarContract.Events.DESCRIPTION, description)
                        putExtra(CalendarContract.EXTRA_EVENT_BEGIN_TIME, beginMillis)
                        putExtra(CalendarContract.EXTRA_EVENT_END_TIME, endMillis)
                    }
                    try {
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "openUrl" -> {
                    val url = call.argument<String>("url") ?: ""
                    if (url.isNotEmpty()) {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url)))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val subject = call.argument<String>("subject") ?: "Join me on CalyxChat"
                    if (text.isNotEmpty()) {
                        try {
                            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_SUBJECT, subject)
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            startActivity(Intent.createChooser(shareIntent, "Share CalyxChat"))
                            result.success(true)
                        } catch (_: Exception) {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun launchCamera() {
        try {
            val file = File(cacheDir, "cam_${System.currentTimeMillis()}.jpg")
            pendingCameraFile = file
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                putExtra(MediaStore.EXTRA_OUTPUT, uri)
                addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, requestCodeCaptureCamera)
        } catch (e: Exception) {
            pendingCameraFile = null
            pendingMediaResult?.error("CAMERA_ERROR", e.message, null)
            pendingMediaResult = null
        }
    }

    private fun launchAudioPicker() {
        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
            type = "audio/*"
            addCategory(Intent.CATEGORY_OPENABLE)
        }
        @Suppress("DEPRECATION")
        startActivityForResult(Intent.createChooser(intent, "Select Audio"), requestCodePickAudio)
    }

    private fun launchContactPicker() {
        val intent = Intent(Intent.ACTION_PICK, ContactsContract.Contacts.CONTENT_URI)
        @Suppress("DEPRECATION")
        startActivityForResult(intent, requestCodePickContact)
    }

    private fun fetchLocation() {
        val res = pendingMediaResult
        pendingMediaResult = null
        if (res == null) return
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER, LocationManager.PASSIVE_PROVIDER)
            var best: Location? = null
            for (p in providers) {
                try {
                    if (lm.isProviderEnabled(p)) {
                        val loc = lm.getLastKnownLocation(p)
                        if (loc != null && (best == null || loc.time > best.time)) {
                            best = loc
                        }
                    }
                } catch (_: SecurityException) {}
            }
            if (best != null && (System.currentTimeMillis() - best.time) < 120_000L) {
                res.success(mapOf("lat" to best.latitude, "lng" to best.longitude, "accuracy" to best.accuracy.toDouble()))
                return
            }

            val activeProvider = providers.firstOrNull {
                try { lm.isProviderEnabled(it) } catch (_: Exception) { false }
            }
            if (activeProvider == null) {
                if (best != null) {
                    res.success(mapOf("lat" to best.latitude, "lng" to best.longitude, "accuracy" to best.accuracy.toDouble()))
                } else {
                    res.error("LOCATION_DISABLED", "Location services are turned off", null)
                }
                return
            }

            var replied = false
            val listener = object : LocationListener {
                override fun onLocationChanged(location: Location) {
                    if (replied) return
                    replied = true
                    try { lm.removeUpdates(this) } catch (_: Exception) {}
                    res.success(mapOf("lat" to location.latitude, "lng" to location.longitude, "accuracy" to location.accuracy.toDouble()))
                }
                override fun onProviderDisabled(provider: String) {}
                override fun onProviderEnabled(provider: String) {}
                @Deprecated("Deprecated in Java")
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
            }
            @Suppress("DEPRECATION")
            lm.requestSingleUpdate(activeProvider, listener, Looper.getMainLooper())
            window.decorView.postDelayed({
                if (!replied) {
                    replied = true
                    try { lm.removeUpdates(listener) } catch (_: Exception) {}
                    if (best != null) {
                        res.success(mapOf("lat" to best.latitude, "lng" to best.longitude, "accuracy" to best.accuracy.toDouble()))
                    } else {
                        res.error("LOCATION_TIMEOUT", "Could not acquire GPS fix", null)
                    }
                }
            }, 6000L)
        } catch (e: Exception) {
            res.error("LOCATION_ERROR", e.message, null)
        }
    }

    private fun readUriPayload(uri: Uri): Map<String, Any>? {
        return try {
            var name = "attachment_${System.currentTimeMillis()}"
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) {
                        val n = cursor.getString(idx)
                        if (!n.isNullOrBlank()) name = n
                    }
                }
            }
            val mime = contentResolver.getType(uri) ?: "application/octet-stream"
            val bytes = contentResolver.openInputStream(uri)?.use { it.readBytes() } ?: return null
            mapOf("name" to name, "bytes" to bytes, "mimeType" to mime)
        } catch (_: Exception) {
            null
        }
    }

    private fun readFullContact(contactUri: Uri): Map<String, Any>? {
        return try {
            var contactId: String? = null
            var displayName = ""
            contentResolver.query(
                contactUri,
                arrayOf(ContactsContract.Contacts._ID, ContactsContract.Contacts.DISPLAY_NAME_PRIMARY),
                null,
                null,
                null
            )?.use { c ->
                if (c.moveToFirst()) {
                    contactId = c.getString(0)
                    displayName = c.getString(1) ?: ""
                }
            }
            val id = contactId ?: return null

            val phones = mutableListOf<String>()
            contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Phone.NUMBER),
                "${ContactsContract.CommonDataKinds.Phone.CONTACT_ID} = ?",
                arrayOf(id),
                null
            )?.use { c ->
                while (c.moveToNext()) {
                    val num = c.getString(0)?.trim()
                    if (!num.isNullOrEmpty() && !phones.contains(num)) phones.add(num)
                }
            }

            val emails = mutableListOf<String>()
            contentResolver.query(
                ContactsContract.CommonDataKinds.Email.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.Email.ADDRESS),
                "${ContactsContract.CommonDataKinds.Email.CONTACT_ID} = ?",
                arrayOf(id),
                null
            )?.use { c ->
                while (c.moveToNext()) {
                    val em = c.getString(0)?.trim()
                    if (!em.isNullOrEmpty() && !emails.contains(em)) emails.add(em)
                }
            }

            var company = ""
            var title = ""
            contentResolver.query(
                ContactsContract.Data.CONTENT_URI,
                arrayOf(
                    ContactsContract.CommonDataKinds.Organization.COMPANY,
                    ContactsContract.CommonDataKinds.Organization.TITLE
                ),
                "${ContactsContract.Data.CONTACT_ID} = ? AND ${ContactsContract.Data.MIMETYPE} = ?",
                arrayOf(id, ContactsContract.CommonDataKinds.Organization.CONTENT_ITEM_TYPE),
                null
            )?.use { c ->
                if (c.moveToFirst()) {
                    company = c.getString(0)?.trim() ?: ""
                    title = c.getString(1)?.trim() ?: ""
                }
            }

            var address = ""
            contentResolver.query(
                ContactsContract.CommonDataKinds.StructuredPostal.CONTENT_URI,
                arrayOf(ContactsContract.CommonDataKinds.StructuredPostal.FORMATTED_ADDRESS),
                "${ContactsContract.CommonDataKinds.StructuredPostal.CONTACT_ID} = ?",
                arrayOf(id),
                null
            )?.use { c ->
                if (c.moveToFirst()) {
                    address = c.getString(0)?.trim() ?: ""
                }
            }

            mapOf(
                "name" to displayName,
                "phones" to phones,
                "emails" to emails,
                "company" to company,
                "title" to title,
                "address" to address
            )
        } catch (_: Exception) {
            null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            requestCodePickGallery, requestCodePickDocument, requestCodePickAudio -> {
                val res = pendingMediaResult
                pendingMediaResult = null
                if (res == null) return
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    res.success(readUriPayload(uri))
                } else {
                    res.success(null)
                }
            }
            requestCodeCaptureCamera -> {
                val res = pendingMediaResult
                val file = pendingCameraFile
                pendingMediaResult = null
                pendingCameraFile = null
                if (res == null) return
                if (resultCode == Activity.RESULT_OK && file != null && file.exists()) {
                    try {
                        val bytes = file.readBytes()
                        file.delete()
                        res.success(mapOf("name" to file.name, "bytes" to bytes, "mimeType" to "image/jpeg"))
                    } catch (_: Exception) {
                        res.success(null)
                    }
                } else {
                    file?.delete()
                    res.success(null)
                }
            }
            requestCodePickContact -> {
                val res = pendingMediaResult
                pendingMediaResult = null
                if (res == null) return
                val uri = data?.data
                if (resultCode == Activity.RESULT_OK && uri != null) {
                    res.success(readFullContact(uri))
                } else {
                    res.success(null)
                }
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
        } else if (requestCode == requestCodeMediaPerm) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val action = pendingMediaAction
            pendingMediaAction = null
            if (!granted) {
                pendingMediaResult?.error("PERMISSION_DENIED", "Permission denied", null)
                pendingMediaResult = null
            } else if (action == "captureCamera") {
                launchCamera()
            } else if (action == "pickAudio") {
                launchAudioPicker()
            }
        } else if (requestCode == requestCodeLocationPerm) {
            val granted = grantResults.any { it == PackageManager.PERMISSION_GRANTED }
            if (!granted) {
                pendingMediaResult?.error("PERMISSION_DENIED", "Location permission denied", null)
                pendingMediaResult = null
            } else {
                fetchLocation()
            }
        } else if (requestCode == requestCodeContactsPerm) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            val action = pendingMediaAction
            pendingMediaAction = null
            if (!granted) {
                pendingMediaResult?.error("PERMISSION_DENIED", "Contacts permission denied", null)
                pendingMediaResult = null
            } else if (action == "getAllPhoneContacts") {
                fetchAllPhoneContacts()
            } else {
                launchContactPicker()
            }
        }
    }

    private fun fetchAllPhoneContacts() {
        val res = pendingMediaResult
        pendingMediaResult = null
        if (res == null) return
        Thread {
            try {
                val grouped = linkedMapOf<String, MutableMap<String, Any>>()
                contentResolver.query(
                    ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                    arrayOf(
                        ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
                        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
                        ContactsContract.CommonDataKinds.Phone.NUMBER
                    ),
                    null,
                    null,
                    "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} ASC"
                )?.use { c ->
                    while (c.moveToNext()) {
                        val cid = c.getString(0) ?: continue
                        val name = (c.getString(1) ?: "").trim()
                        val num = (c.getString(2) ?: "").trim()
                        if (name.isEmpty() || num.isEmpty()) continue
                        val entry = grouped.getOrPut(cid) {
                            mutableMapOf(
                                "name" to name,
                                "phone" to num,
                                "phones" to mutableListOf<String>()
                            )
                        }
                        @Suppress("UNCHECKED_CAST")
                        val list = entry["phones"] as MutableList<String>
                        if (!list.contains(num)) list.add(num)
                    }
                }
                val resultList = grouped.values.toList()
                runOnUiThread { res.success(resultList) }
            } catch (e: Exception) {
                runOnUiThread { res.error("CONTACTS_ERROR", e.message, null) }
            }
        }.start()
    }
}
