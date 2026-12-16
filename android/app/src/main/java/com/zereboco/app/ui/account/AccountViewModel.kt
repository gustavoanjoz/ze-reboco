package com.zereboco.app.ui.account

import android.content.Context
import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import coil3.SingletonImageLoader
import com.zereboco.app.core.data.AccountRepository
import com.zereboco.app.core.data.AddressRepository
import com.zereboco.app.core.data.Appearance
import com.zereboco.app.core.data.AvatarRepository
import com.zereboco.app.core.data.SettingsRepository
import com.zereboco.app.core.database.ZeRebocoDatabase
import com.zereboco.app.core.model.Address
import com.zereboco.app.core.network.Server
import com.zereboco.app.core.network.toAppError
import com.zereboco.app.core.session.Session
import dagger.hilt.android.lifecycle.HiltViewModel
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import java.io.File
import javax.inject.Inject

@HiltViewModel
class AccountViewModel @Inject constructor(
    @ApplicationContext private val context: Context,
    private val settings: SettingsRepository,
    private val db: ZeRebocoDatabase,
    private val okHttp: OkHttpClient,
    private val account: AccountRepository,
    addresses: AddressRepository,
    private val avatars: AvatarRepository,
) : ViewModel() {
    /** Foto de perfil guardada no aparelho (null = iniciais). */
    val photo: StateFlow<File?> = avatars.photo

    private val _photoBusy = MutableStateFlow(false)
    val photoBusy: StateFlow<Boolean> = _photoBusy.asStateFlow()

    private val _photoError = MutableStateFlow<String?>(null)
    val photoError: StateFlow<String?> = _photoError.asStateFlow()

    fun uploadPhoto(uri: Uri) = photoAction { avatars.upload(uri) }

    fun removePhoto() = photoAction { avatars.remove() }

    private fun photoAction(block: suspend () -> Result<Unit>) {
        if (_photoBusy.value) return
        _photoBusy.value = true
        _photoError.value = null
        viewModelScope.launch {
            block().onFailure { e ->
                _photoError.value = if (e is IllegalArgumentException) e.message else e.toAppError().message
            }
            _photoBusy.value = false
        }
    }

    /** Endereço de entrega escolhido (aparece ao lado de "Endereços"). */
    val address: StateFlow<Address?> = addresses.selected

    /** Sessão (null = não entrou). O perfil vem da cópia do aparelho e é atualizado ao abrir a Conta. */
    val session: StateFlow<Session?> = account.session

    private val _loggingOut = MutableStateFlow(false)
    val loggingOut: StateFlow<Boolean> = _loggingOut.asStateFlow()

    val appearance: StateFlow<Appearance> = settings.appearance
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), Appearance.System)

    val server: StateFlow<Server> = settings.server
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), Server.Default)

    /** Espaço usado pelo cache (catálogo + fotos + respostas), em bytes. null = calculando. */
    private val _cacheBytes = MutableStateFlow<Long?>(null)
    val cacheBytes: StateFlow<Long?> = _cacheBytes.asStateFlow()

    private val _clearing = MutableStateFlow(false)
    val clearing: StateFlow<Boolean> = _clearing.asStateFlow()

    init {
        measureCache()
        viewModelScope.launch { account.refreshProfile() }
    }

    fun logout() {
        if (_loggingOut.value) return
        _loggingOut.value = true
        viewModelScope.launch {
            try {
                account.logout()
            } finally {
                _loggingOut.value = false
            }
        }
    }

    fun setAppearance(value: Appearance) {
        viewModelScope.launch { settings.setAppearance(value) }
    }

    fun setServer(value: Server) {
        viewModelScope.launch {
            if (value != server.value) {
                settings.setServer(value)
                // A sessão de um servidor não vale no outro.
                account.forgetSession()
                // Outro servidor = outro catálogo: o cache antigo não vale mais.
                clearCacheNow()
            }
        }
    }

    fun clearCache() {
        viewModelScope.launch { clearCacheNow() }
    }

    private suspend fun clearCacheNow() {
        _clearing.value = true
        withContext(Dispatchers.IO) {
            db.clearAllTables()
            SingletonImageLoader.get(context).let { loader ->
                loader.memoryCache?.clear()
                loader.diskCache?.clear()
            }
            runCatching { okHttp.cache?.evictAll() }
            runCatching { context.cacheDir.resolve("mapa").deleteRecursively() }
        }
        _clearing.value = false
        measureCache()
    }

    private fun measureCache() {
        viewModelScope.launch {
            _cacheBytes.value = withContext(Dispatchers.IO) {
                val dbFile = context.getDatabasePath("zereboco.db")
                listOf(context.cacheDir, dbFile.parentFile).sumOf { it?.sizeOnDisk() ?: 0L }
            }
        }
    }

    private fun File.sizeOnDisk(): Long = if (isFile) length() else listFiles()?.sumOf { it.sizeOnDisk() } ?: 0L
}
