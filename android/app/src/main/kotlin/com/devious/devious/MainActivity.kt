package com.devious.devious

import android.os.Build
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.TextView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var privacyMode = false
    private var shield: View? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "devious/privacy")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setPrivacyMode" -> {
                        privacyMode = call.arguments as? Boolean ?: false
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            // Vide l'aperçu du sélecteur d'apps sur Android 13+
                            // sans interdire les captures d'écran.
                            setRecentsScreenshotEnabled(!privacyMode)
                        }
                        if (!privacyMode) hideShield()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onPause() {
        // Filet de sécurité pour les versions d'Android sans
        // setRecentsScreenshotEnabled : on recouvre l'activité avant que le
        // système ne prenne sa capture.
        if (privacyMode) showShield()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        hideShield()
    }

    private fun showShield() {
        if (shield != null) return
        // FLAG_SECURE vide aussi l'aperçu du sélecteur sur les anciens Android.
        // Il est retiré dans onResume : les captures d'écran restent permises
        // quand l'app est au premier plan.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val root = findViewById<ViewGroup>(android.R.id.content) ?: return
        val cover = FrameLayout(this).apply {
            setBackgroundColor(0xFF0E110F.toInt())
            addView(
                TextView(this@MainActivity).apply {
                    text = "Devious"
                    setTextColor(0xFFFFFFFF.toInt())
                    textSize = 20f
                    letterSpacing = 0.08f
                    gravity = android.view.Gravity.CENTER
                },
                FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT
                )
            )
        }
        root.addView(
            cover,
            ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT
            )
        )
        shield = cover
    }

    private fun hideShield() {
        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        shield?.let { view ->
            (view.parent as? ViewGroup)?.removeView(view)
        }
        shield = null
    }
}
