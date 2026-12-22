// TAMBAHAN P4a: status sesi. Saat server menjawab 401, token dihapus dan layar menampilkan tombol masuk.
// Data outbox (PENDING) tidak disentuh.
package id.unsri.musiwatch.auth

import android.content.Context
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow

object Sesi {
    private var status: MutableStateFlow<Boolean>? = null

    @Synchronized
    private fun flow(ctx: Context): MutableStateFlow<Boolean> =
        status ?: MutableStateFlow(TokenStore.load(ctx) != null).also { status = it }

    fun aktif(ctx: Context): StateFlow<Boolean> = flow(ctx)

    fun mulai(ctx: Context, token: String) {
        TokenStore.save(ctx, token)
        flow(ctx).value = true
    }

    fun berakhir(ctx: Context) {
        TokenStore.clear(ctx)
        flow(ctx).value = false
    }
}
