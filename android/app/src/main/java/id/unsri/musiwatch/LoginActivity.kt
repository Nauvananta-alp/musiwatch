// TAMBAHAN P4a: layar masuk. Kata sandi hanya dikirim ke API lewat TLS dan tidak disimpan;
// yang disimpan hanya access token, terenkripsi dengan kunci Android Keystore (TokenStore).
package id.unsri.musiwatch

import android.content.Context
import android.os.Bundle
import android.text.InputType
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.lifecycle.lifecycleScope
import id.unsri.musiwatch.auth.Sesi
import id.unsri.musiwatch.data.AppDb
import id.unsri.musiwatch.net.BASE_URL
import id.unsri.musiwatch.net.buildClient
import id.unsri.musiwatch.sync.requestSyncNow
import java.io.IOException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONObject

class LoginActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val nama = EditText(this).apply { hint = "Nama pengguna"; contentDescription = "input-nama" }
        val sandi = EditText(this).apply {
            hint = "Kata sandi"; contentDescription = "input-sandi"
            inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_PASSWORD
        }
        val tombol = Button(this).apply { text = "Masuk sekarang" }
        val pesan = TextView(this)
        val akar = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            listOf(nama, sandi, tombol, pesan).forEach { addView(it) }
        }
        ViewCompat.setOnApplyWindowInsetsListener(akar) { v, insets ->
            val b = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.setPadding(b.left + 32, b.top + 32, b.right + 32, b.bottom)
            insets
        }
        setContentView(akar)

        tombol.setOnClickListener {
            tombol.isEnabled = false
            lifecycleScope.launch {
                val galat = masuk(nama.text.toString().trim(), sandi.text.toString())
                sandi.text.clear()
                tombol.isEnabled = true
                if (galat == null) finish() else pesan.text = galat
            }
        }
    }

    /** Mengembalikan null bila berhasil, atau pesan kesalahan. */
    private suspend fun masuk(nama: String, sandi: String): String? = withContext(Dispatchers.IO) {
        val prefs = getSharedPreferences("sync", Context.MODE_PRIVATE)
        val dao = AppDb.get(applicationContext).measurementDao()
        val akunLama = prefs.getString("akun", null)
        val gantiAkun = akunLama != null && akunLama != nama
        // Server mencatat petugas dari token, jadi data tertunda harus dikirim oleh akun yang membuatnya.
        if (gantiAkun && dao.pending().isNotEmpty()) return@withContext "Masih ada data $akunLama yang belum terkirim"
        val body = JSONObject().put("username", nama).put("password", sandi).toString()
        val req = Request.Builder().url("$BASE_URL/v1/auth/login")
            .post(body.toRequestBody("application/json".toMediaType())).build()
        try {
            buildClient(withRetry = false).newCall(req).execute().use { r ->
                if (r.code == 401) return@withContext "Nama pengguna atau kata sandi salah"
                if (!r.isSuccessful) return@withContext "Server bermasalah (${r.code})"
                val token = JSONObject(r.body!!.string()).getString("access_token")
                if (gantiAkun) { dao.hapusSelainPending(); prefs.edit().remove("cursor").apply() }
                prefs.edit().putString("akun", nama).apply()
                Sesi.mulai(applicationContext, token)
            }
            requestSyncNow(applicationContext)
            null
        } catch (e: IOException) {
            "Tidak bisa terhubung: ${e.javaClass.simpleName}"
        }
    }
}
