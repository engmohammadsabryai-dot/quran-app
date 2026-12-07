package com.quran.memorization.mushaf

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var pendingCredentialResult: MethodChannel.Result? = null
    private val credentialRequest = 4683

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "quran_app/parent_device_auth")
            .setMethodCallHandler { call, result ->
                if (call.method == "confirmDeviceCredential") confirmCredential(result)
                else result.notImplemented()
            }
    }

    @Suppress("DEPRECATION")
    private fun confirmCredential(result: MethodChannel.Result) {
        if (pendingCredentialResult != null) {
            result.success(false)
            return
        }
        val keyguard = getSystemService(KeyguardManager::class.java)
        val intent = if (keyguard?.isDeviceSecure == true) {
            keyguard.createConfirmDeviceCredentialIntent(
                "تأكيد ولي الأمر",
                "أكّد قفل الجهاز قبل تعيين رمز ولي الأمر في التطبيق."
            )
        } else null
        if (intent == null) {
            result.error("NO_DEVICE_LOCK", "A secure device screen lock is required", null)
            return
        }
        pendingCredentialResult = result
        try {
            startActivityForResult(intent, credentialRequest)
        } catch (error: RuntimeException) {
            pendingCredentialResult = null
            result.error("DEVICE_AUTH_UNAVAILABLE", "Device authentication is unavailable", null)
        }
    }

    @Deprecated("Used for Android's device-credential confirmation activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == credentialRequest) {
            val pending = pendingCredentialResult
            pendingCredentialResult = null
            pending?.success(resultCode == Activity.RESULT_OK)
        } else {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }
}
