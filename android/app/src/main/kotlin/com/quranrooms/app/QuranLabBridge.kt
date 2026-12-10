package com.quranrooms.app

// Quran Lab's TajweedFormer, on the Android side of the تسميع channel.
//
// This file is parked here, outside src/main, because it needs three things the
// shipping build does not have yet. Move it into
// android/app/src/main/kotlin/com/quranrooms/app/ once they are in place:
//
//   1. the SDK:  implementation("ai.quranlab:tajweedformer:4.1.0")
//      in android/app/build.gradle.kts dependencies, with mavenCentral() in
//      android/settings.gradle.kts (it is already there).
//   2. minSdk 26: the AAR asks for it, and the app is on 24 today. Raising it
//      drops Android 7 phones, so it is a decision, not a detail.
//   3. the key: QURANLAB_KEY=qlk_v1_... in android/local.properties (never in
//      the repository), read into a BuildConfig field. The key is tied to
//      applicationId com.quranrooms.app and needs the signing certificate
//      digests registered on its page before a release install is served.
//
// The licence is NPL-1.3, accepted 10 December 2026: free, never sold, never
// used to train another model, and the output is never presented as a ruling.

import ai.quranlab.tajweedformer.TajweedClient
import ai.quranlab.tajweedformer.TajweedSessionOptions
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.runBlocking

class QuranLabBridge(private val ctx: android.content.Context) : MethodChannel.MethodCallHandler {
    private var client: TajweedClient? = null

    companion object {
        const val CHANNEL = "quranrooms/quranlab"
    }

    fun attach(messenger: BinaryMessenger) {
        MethodChannel(messenger, CHANNEL).setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val key = try {
            Class.forName("com.quranrooms.app.BuildConfig")
                .getField("QURANLAB_KEY").get(null) as String
        } catch (e: Throwable) {
            ""
        }
        when (call.method) {
            // No key, no SDK: تسميع stays on the letters-only model.
            "available" -> result.success(key.isNotEmpty())
            "prepare" -> runBlocking {
                try {
                    val c = client ?: TajweedClient(ctx, key).also { client = it }
                    // First run downloads and verifies the model (55.5 MB).
                    c.model()
                    result.success(null)
                } catch (e: Throwable) {
                    result.error("quranlab", e.message ?: "model failed", null)
                }
            }
            "take" -> runBlocking {
                try {
                    val c = client ?: throw IllegalStateException("prepare first")
                    val samples = call.arguments as FloatArray
                    val model = c.model()
                    val session = model.session()
                    session.push(samples)
                    val heads = session.finish()
                    // The words, not the sounds: تسميع compares words with the
                    // words of the page it is showing him. The take's decoded
                    // layer is already split at its word bar.
                    // `decoded.text` joins the take's tokens, which comes out
                    // as single letters and phoneme marks; `decoded.words`
                    // splits them at the model's own word bar, which is what
                    // تسميع compares with the words of the page.
                    val words = heads.decoded().words.map { it.text }
                    result.success(words.filter { it.isNotBlank() })
                } catch (e: Throwable) {
                    result.error("quranlab", e.message ?: "take failed", null)
                }
            }
            "release" -> {
                client = null
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }
}
