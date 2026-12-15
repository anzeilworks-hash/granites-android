package `in`.anzeilworks.granites_android

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.nio.charset.StandardCharsets
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "in.anzeilworks.granites_android/secure_store"
        private const val MEDIA_CHANNEL = "in.anzeilworks.granites_android/media_picker"
        private const val PICK_LOGO_REQ = 4401
        private const val PREFS_NAME = "granites_secure_box"
        private const val KEY_ALIAS = "granites_247_keystore_aes_v1"
        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
    }

    private var pendingPickResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            val key = call.argument<String>("key")
            when (call.method) {
                "write" -> {
                    val value = call.argument<String>("value")
                    if (key.isNullOrEmpty() || value == null) {
                        result.error("INVALID_ARGS", "key and value required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        writeEncrypted(key, value)
                        result.success(null)
                    } catch (e: Exception) {
                        result.error("KEYSTORE_WRITE_ERR", e.message, null)
                    }
                }
                "read" -> {
                    if (key.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "key required", null)
                        return@setMethodCallHandler
                    }
                    try {
                        result.success(readDecrypted(key))
                    } catch (e: Exception) {
                        // Corrupted/invalidated cipher entry: clear entry so caller re-authenticates cleanly
                        prefs().edit().remove(key).apply()
                        result.success(null)
                    }
                }
                "delete" -> {
                    if (key.isNullOrEmpty()) {
                        result.error("INVALID_ARGS", "key required", null)
                        return@setMethodCallHandler
                    }
                    prefs().edit().remove(key).apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MEDIA_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "pickLogoImage") {
                if (pendingPickResult != null) {
                    result.error("BUSY", "File picker already active", null)
                    return@setMethodCallHandler
                }
                pendingPickResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "image/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf("image/png", "image/jpeg", "image/webp", "image/svg+xml")
                    )
                }
                startActivityForResult(intent, PICK_LOGO_REQ)
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK_LOGO_REQ) return
        val pending = pendingPickResult ?: return
        pendingPickResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            pending.success(null)
            return
        }
        try {
            val uri: Uri = data.data!!
            val mime = contentResolver.getType(uri) ?: "image/png"
            val name = queryFileName(uri) ?: "logo.png"
            val bytes = readUriBytes(uri, 2 * 1024 * 1024)
            if (bytes == null) {
                pending.error("TOO_LARGE", "Logo file must be under 2 MB.", null)
                return
            }
            val dataUrl = "data:$mime;base64," + Base64.encodeToString(bytes, Base64.NO_WRAP)
            pending.success(mapOf("filename" to name, "data_url" to dataUrl))
        } catch (e: Exception) {
            pending.error("PICK_ERR", e.message, null)
        }
    }

    private fun queryFileName(uri: Uri): String? {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) return c.getString(0)
        }
        return null
    }

    private fun readUriBytes(uri: Uri, maxBytes: Int): ByteArray? {
        contentResolver.openInputStream(uri)?.use { input ->
            val out = ByteArrayOutputStream()
            val buf = ByteArray(8192)
            var total = 0
            while (true) {
                val n = input.read(buf)
                if (n <= 0) break
                total += n
                if (total > maxBytes) return null
                out.write(buf, 0, n)
            }
            return out.toByteArray()
        }
        return null
    }

    private fun prefs() = applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    private fun getOrCreateKey(): SecretKey {
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existing = ks.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        gen.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .build()
        )
        return gen.generateKey()
    }

    private fun writeEncrypted(key: String, plaintext: String) {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
        val iv = cipher.iv
        val ciphertext = cipher.doFinal(plaintext.toByteArray(StandardCharsets.UTF_8))
        val payload = Base64.encodeToString(iv, Base64.NO_WRAP) + ":" +
            Base64.encodeToString(ciphertext, Base64.NO_WRAP)
        prefs().edit().putString(key, payload).apply()
    }

    private fun readDecrypted(key: String): String? {
        val encoded = prefs().getString(key, null) ?: return null
        val parts = encoded.split(":", limit = 2)
        if (parts.size != 2) return null
        val iv = Base64.decode(parts[0], Base64.NO_WRAP)
        val ciphertext = Base64.decode(parts[1], Base64.NO_WRAP)
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.DECRYPT_MODE, getOrCreateKey(), GCMParameterSpec(128, iv))
        val plain = cipher.doFinal(ciphertext)
        return String(plain, StandardCharsets.UTF_8)
    }
}
