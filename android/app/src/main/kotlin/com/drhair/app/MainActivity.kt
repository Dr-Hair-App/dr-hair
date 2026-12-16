package com.drhair.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.Settings
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import androidx.core.app.NotificationCompat
import androidx.core.content.FileProvider
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.GetCredentialInterruptedException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import androidx.credentials.exceptions.GetCredentialUnsupportedException
import androidx.credentials.exceptions.NoCredentialException
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    companion object {
        const val METHOD_CHANNEL = "com.drhair.app/notifications"
        const val GOOGLE_AUTH_CHANNEL = "com.drhair.app/google_auth"
        const val UPDATE_CHANNEL = "com.drhair.app/android_update"
        const val CHANNEL_ID = "high_importance_channel"
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "androidSdk" -> result.success(Build.VERSION.SDK_INT)
                "canInstall" -> result.success(Build.VERSION.SDK_INT < Build.VERSION_CODES.O || packageManager.canRequestPackageInstalls())
                "openInstallSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                    }
                    result.success(null)
                }
                "install" -> {
                    try {
                        val path = call.argument<String>("path") ?: throw IllegalArgumentException("Missing APK path")
                        val expectedSigner = call.argument<String>("signerSha256") ?: throw IllegalArgumentException("Missing signer")
                        installVerifiedUpdate(path, expectedSigner)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("UPDATE_INSTALL_FAILED", error.message ?: "Unable to install update", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "showNotification") {
                val title = call.argument<String>("title") ?: "Dr. Hair"
                val body = call.argument<String>("body") ?: ""
                val id = (System.currentTimeMillis() % 100000).toInt()
                showHeadsUpNotification(id, title, body)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GOOGLE_AUTH_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "signInWithBottomSheet") {
                val serverClientId = call.argument<String>("serverClientId")
                if (serverClientId.isNullOrBlank()) {
                    result.error("MISSING_SERVER_CLIENT_ID", "Server client ID is required", null)
                    return@setMethodCallHandler
                }
                launchGoogleBottomSheet(serverClientId, result)
            } else {
                result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun installVerifiedUpdate(path: String, expectedSigner: String) {
        val file = File(path).canonicalFile
        val updates = File(filesDir, "updates").canonicalFile
        require(file.parentFile == updates && file.name.matches(Regex("drhair-[A-Za-z0-9_-]{1,128}\\.apk")) && file.isFile) { "Invalid update file" }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !packageManager.canRequestPackageInstalls()) {
            throw IllegalStateException("Allow app installations in Android settings first")
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
        val archive = packageManager.getPackageArchiveInfo(file.path, flags) ?: throw IllegalArgumentException("Invalid APK")
        val installed = packageManager.getPackageInfo(packageName, flags)
        require(archive.packageName == packageName) { "APK package does not match" }
        val newVersion = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) archive.longVersionCode else archive.versionCode.toLong()
        val currentVersion = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) installed.longVersionCode else installed.versionCode.toLong()
        require(newVersion > currentVersion) { "APK version is not newer" }
        val newSignatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) archive.signingInfo?.apkContentsSigners else archive.signatures
        val oldSignatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) installed.signingInfo?.apkContentsSigners else installed.signatures
        require(newSignatures?.size == 1 && oldSignatures?.size == 1) { "Unsupported APK signer" }
        val fingerprint = MessageDigest.getInstance("SHA-256").digest(newSignatures!![0].toByteArray()).joinToString("") { "%02x".format(it) }
        require(fingerprint.equals(expectedSigner, ignoreCase = true) && newSignatures[0] == oldSignatures!![0]) { "APK signing certificate does not match" }
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
    }

    private fun launchGoogleBottomSheet(serverClientId: String, result: MethodChannel.Result) {
        try {
            val googleIdOption = GetGoogleIdOption.Builder()
                .setFilterByAuthorizedAccounts(false)
                .setAutoSelectEnabled(false)
                .setServerClientId(serverClientId)
                .build()
            val request = GetCredentialRequest.Builder()
                .addCredentialOption(googleIdOption)
                .build()
            val credentialManager = CredentialManager.create(this)
            credentialManager.getCredentialAsync(
                this,
                request,
                null,
                Executors.newSingleThreadExecutor(),
                object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                    override fun onResult(response: GetCredentialResponse) {
                        val credential = response.credential
                        if (credential is CustomCredential &&
                            credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                            val googleCred = GoogleIdTokenCredential.createFrom(credential.data)
                            runOnUiThread {
                                result.success(mapOf(
                                    "idToken" to googleCred.idToken,
                                    "email" to googleCred.id,
                                    "displayName" to googleCred.displayName,
                                    "photoUrl" to googleCred.profilePictureUri?.toString(),
                                ))
                            }
                        } else {
                            runOnUiThread {
                                result.error("UNEXPECTED_CREDENTIAL", "Unexpected credential type", null)
                            }
                        }
                    }

                    override fun onError(e: GetCredentialException) {
                        runOnUiThread {
                            when (e) {
                                is GetCredentialCancellationException ->
                                    result.error("CANCELED", e.message, null)
                                is NoCredentialException,
                                is GetCredentialUnsupportedException,
                                is GetCredentialProviderConfigurationException,
                                is GetCredentialInterruptedException ->
                                    result.error("UI_UNAVAILABLE", e.message, null)
                                else ->
                                    result.error("CREDENTIAL_ERROR", e.message, null)
                            }
                        }
                    }
                }
            )
        } catch (e: Exception) {
            result.error("CREDENTIAL_ERROR", e.message, null)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channelName = "Dr. Hair Notifications"
            val descriptionText = "Important notifications, clinical care reminders, and orders from Dr. Hair"
            val importance = NotificationManager.IMPORTANCE_HIGH

            val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            val audioAttributes = AudioAttributes.Builder()
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .build()

            val channel = NotificationChannel(CHANNEL_ID, channelName, importance).apply {
                description = descriptionText
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 250, 250, 250)
                enableLights(true)
                setShowBadge(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                setSound(soundUri, audioAttributes)
            }
            val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun showHeadsUpNotification(id: Int, title: String, body: String) {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            this,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        )

        val soundUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setDefaults(Notification.DEFAULT_ALL)
            .setSound(soundUri)
            .setVibrate(longArrayOf(0, 250, 250, 250))
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        val notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(id, notification)
    }
}
