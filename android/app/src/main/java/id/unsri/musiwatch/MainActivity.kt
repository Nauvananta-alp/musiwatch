// TAMBAHAN P1: layar praktik dua fungsi sesuai Modul P1 Langkah 4.
// (a) muat 50 stasiun beberapa kali dan tampilkan durasi, median, dan maksimum;
// (b) panggil /v1/flaky 20 kali tanpa dan dengan retry, tampilkan sukses, gagal, dan durasi tiap panggilan.
// Layar dibuat dengan View biasa (tanpa XML) agar cukup satu file. Panggilan jaringan berjalan di
// Dispatchers.IO lewat fungsi di net/HttpClients.kt, bukan di main thread.
package id.unsri.musiwatch

import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.text.InputType
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.lifecycle.lifecycleScope
import id.unsri.musiwatch.net.BASE_URL
import id.unsri.musiwatch.net.buildClient
import id.unsri.musiwatch.net.loadStations
import id.unsri.musiwatch.net.runFlakyTest
import id.unsri.musiwatch.sync.schedulePeriodicSync
import kotlinx.coroutines.launch

class MainActivity : ComponentActivity() {

    private lateinit var output: TextView
    private lateinit var buttons: List<Button>

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        schedulePeriodicSync(this)   // P3: sinkronisasi berkala 15 menit

        val profil = EditText(this).apply {
            hint = "Profil jaringan (full / hsdpa / edge)"
            setText(intent.getStringExtra("profil") ?: "full")   // bisa diisi lewat adb: --es profil hsdpa
            inputType = InputType.TYPE_CLASS_TEXT
        }
        val btnStations = Button(this).apply { text = "Muat 50 stasiun x10" }
        val btnNoRetry = Button(this).apply { text = "Uji /v1/flaky 20x TANPA retry" }
        val btnRetry = Button(this).apply { text = "Uji /v1/flaky 20x DENGAN retry" }
        output = TextView(this).apply {
            typeface = Typeface.MONOSPACE
            textSize = 12f
            setTextIsSelectable(true)
            text = "Server: $BASE_URL\n"
        }
        val btnPengukuran = Button(this).apply { text = "Pengukuran lapangan (P3)" }
        val btnLogin = Button(this).apply { text = "Masuk / ganti akun (P4a)" }
        buttons = listOf(btnLogin, btnPengukuran, btnStations, btnNoRetry, btnRetry)

        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
            addView(profil)
            buttons.forEach { addView(it) }
            addView(output)
        }
        val root = ScrollView(this).apply { addView(column) }
        ViewCompat.setOnApplyWindowInsetsListener(root) { v, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        setContentView(root)

        btnLogin.setOnClickListener { startActivity(Intent(this, LoginActivity::class.java)) }
        btnPengukuran.setOnClickListener { startActivity(Intent(this, PengukuranActivity::class.java)) }
        btnStations.setOnClickListener { muatStasiun(profil.text.toString().ifBlank { "?" }) }
        btnNoRetry.setOnClickListener { ujiFlaky(withRetry = false) }
        btnRetry.setOnClickListener { ujiFlaky(withRetry = true) }
    }

    /** Muat 50 stasiun sebanyak [ulang] kali dengan satu klien (koneksi pertama baru, sisanya dipakai ulang). */
    private fun muatStasiun(profil: String, ulang: Int = 10) = jalankan {
        val client = buildClient(withRetry = false, applicationContext)
        val durasi = mutableListOf<Long>()
        tulis("\n== Muat 50 stasiun, profil: $profil ==")
        repeat(ulang) { i ->
            try {
                val (ms, body) = loadStations(client, limit = 50)
                durasi += ms
                tulis("#${i + 1}: $ms ms (${body.length} karakter)")
            } catch (e: Exception) {
                tulis("#${i + 1}: GAGAL ${e.javaClass.simpleName}: ${e.message}")
            }
        }
        if (durasi.isNotEmpty()) {
            val urut = durasi.sorted()
            val median = if (urut.size % 2 == 1) urut[urut.size / 2].toDouble()
                         else (urut[urut.size / 2 - 1] + urut[urut.size / 2]) / 2.0
            tulis("Profil $profil -> median ${"%.1f".format(median)} ms, maks ${urut.last()} ms, " +
                  "panggilan pertama ${durasi.first()} ms")
        }
    }

    private fun ujiFlaky(withRetry: Boolean) = jalankan {
        val label = if (withRetry) "DENGAN retry" else "TANPA retry"
        tulis("\n== /v1/flaky 20x $label ==")
        val hasil = runFlakyTest(buildClient(withRetry, applicationContext), n = 20)
        hasil.forEachIndexed { i, r ->
            val status = if (r.ok) "sukses" else "gagal"
            tulis("#${i + 1}: $status (kode ${r.code ?: "-"}) ${r.durationMs} ms")
        }
        val sukses = hasil.count { it.ok }
        tulis("Ringkasan $label: sukses $sukses, gagal ${hasil.size - sukses}, " +
              "durasi maks ${hasil.maxOf { it.durationMs }} ms")
    }

    /** Jalankan pekerjaan di coroutine milik Activity; tombol dimatikan selama berjalan. */
    private fun jalankan(blok: suspend () -> Unit) {
        buttons.forEach { it.isEnabled = false }
        lifecycleScope.launch {
            try {
                blok()
            } catch (e: Exception) {
                tulis("Error: ${e.javaClass.simpleName}: ${e.message}")
            } finally {
                buttons.forEach { it.isEnabled = true }
            }
        }
    }

    private fun tulis(baris: String) {
        output.append(baris + "\n")
    }
}
