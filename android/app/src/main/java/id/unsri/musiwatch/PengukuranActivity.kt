// TAMBAHAN P3: layar pengukuran offline-first. Data selalu ditulis ke Room dulu (PENDING), lalu
// requestSyncNow menjadwalkan SyncWorker. Daftar membaca Room lewat Flow dan menampilkan ikon syncState.
// Mengetuk satu baris memuatnya ke formulir untuk dikoreksi (id dan version dipertahankan).
package id.unsri.musiwatch

import android.content.Intent
import android.os.Bundle
import android.text.InputType
import android.view.View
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
import id.unsri.musiwatch.auth.Sesi
import id.unsri.musiwatch.data.AppDb
import id.unsri.musiwatch.data.MeasurementEntity
import id.unsri.musiwatch.sync.requestSyncNow
import kotlinx.coroutines.launch

class PengukuranActivity : ComponentActivity() {
    private var diedit: MeasurementEntity? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        val dao = AppDb.get(this).measurementDao()

        val stasiun = kolom("Stasiun", "input-stasiun", "S-001", InputType.TYPE_CLASS_TEXT)
        val angka = InputType.TYPE_CLASS_NUMBER or InputType.TYPE_NUMBER_FLAG_DECIMAL
        val ph = kolom("pH (0 sampai 14)", "input-ph", "", angka)
        val ntu = kolom("Kekeruhan (NTU)", "input-ntu", "", angka)
        val simpan = Button(this).apply { text = "Simpan pengukuran" }
        val masuk = Button(this).apply { text = "Sesi berakhir. Masuk lagi"; visibility = View.GONE }
        val info = TextView(this).apply { setPadding(0, 16, 0, 16) }
        val daftar = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        val isi = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(32, 32, 32, 32)
            listOf(stasiun, ph, ntu, simpan, masuk, info, daftar).forEach { addView(it) }
        }
        val akar = ScrollView(this).apply { addView(isi) }
        ViewCompat.setOnApplyWindowInsetsListener(akar) { v, insets ->
            val b = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            v.setPadding(b.left, b.top, b.right, b.bottom)
            insets
        }
        setContentView(akar)

        masuk.setOnClickListener { startActivity(Intent(this, LoginActivity::class.java)) }
        lifecycleScope.launch {
            Sesi.aktif(applicationContext).collect { masuk.visibility = if (it) View.GONE else View.VISIBLE }
        }

        simpan.setOnClickListener {
            val nilaiPh = ph.text.toString().toDoubleOrNull()
            if (nilaiPh == null || nilaiPh !in 0.0..14.0) { ph.error = "Isi pH 0 sampai 14"; return@setOnClickListener }
            val nilaiNtu = ntu.text.toString().toDoubleOrNull()
            val lama = diedit
            val baris = lama?.copy(ph = nilaiPh, turbidityNtu = nilaiNtu, syncState = "PENDING")
                ?: MeasurementEntity(
                    stationId = stasiun.text.toString().ifBlank { "S-001" }, officerId = "saya",
                    ph = nilaiPh, turbidityNtu = nilaiNtu, tempC = null, note = null,
                    measuredAt = System.currentTimeMillis(),
                )
            lifecycleScope.launch {
                dao.upsert(baris)
                requestSyncNow(applicationContext)
            }
            diedit = null
            simpan.text = "Simpan pengukuran"
            ph.text.clear(); ntu.text.clear()
        }

        lifecycleScope.launch {
            dao.observeAll().collect { semua ->
                val n = semua.groupingBy { it.syncState }.eachCount()
                info.text = "Total ${semua.size}: tersinkron ${n["SYNCED"] ?: 0}, " +
                    "menunggu ${n["PENDING"] ?: 0}, konflik ${n["CONFLICT"] ?: 0}"
                daftar.removeAllViews()
                semua.forEach { m -> daftar.addView(TextView(this@PengukuranActivity).apply {
                    val status = when (m.syncState) {
                        "SYNCED" -> "\u2714 tersinkron"
                        "REJECTED" -> "\u2716 ditolak (di luar wilayah)"
                        "CONFLICT" -> "\u26A0 konflik"
                        else -> "\u23F3 menunggu"
                    }
                    text = "${m.stationId}  pH ${m.ph}  NTU ${m.turbidityNtu ?: "-"}  v${m.version ?: "-"}\n$status  (${m.id.take(8)})"
                    textSize = 16f
                    setPadding(0, 20, 0, 20)
                    setOnClickListener {
                        diedit = m
                        stasiun.setText(m.stationId); ph.setText(m.ph?.toString() ?: ""); ntu.setText(m.turbidityNtu?.toString() ?: "")
                        simpan.text = "Simpan koreksi"
                    }
                }) }
            }
        }
    }

    private fun kolom(petunjuk: String, nama: String, awal: String, tipe: Int) = EditText(this).apply {
        hint = petunjuk; contentDescription = nama; inputType = tipe; setText(awal)
    }
}
