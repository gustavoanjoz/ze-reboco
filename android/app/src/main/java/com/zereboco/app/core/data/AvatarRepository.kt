package com.zereboco.app.core.data

import android.content.Context
import android.net.Uri
import com.zereboco.app.core.di.AppScope
import com.zereboco.app.core.image.AvatarImage
import com.zereboco.app.core.network.ZeRebocoApi
import com.zereboco.app.core.session.SessionStore
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.mapLatest
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.RequestBody.Companion.toRequestBody
import java.io.File
import javax.inject.Inject
import javax.inject.Singleton

/**
 * Foto de perfil. Fica guardada no aparelho (files/foto) com a versão do servidor no nome do
 * arquivo: abre sem internet e só baixa de novo quando a versão muda (foto trocada em outro
 * aparelho). Saiu da conta, a foto some do aparelho.
 */
@OptIn(ExperimentalCoroutinesApi::class)
@Singleton
class AvatarRepository @Inject constructor(
    @ApplicationContext private val context: Context,
    private val api: ZeRebocoApi,
    private val sessions: SessionStore,
    @AppScope scope: CoroutineScope,
) {
    private val dir = File(context.filesDir, "foto")

    /** Arquivo da foto atual, ou null (sem conta, sem foto ou ainda sem conseguir baixar). */
    val photo: StateFlow<File?> = sessions.session
        .map { session -> session?.let { it.user?.avatarUpdatedAt ?: NO_PHOTO } }
        // Sem distinctUntilChanged: cada atualização do perfil confere de novo (barato quando o
        // arquivo já existe) e assim tenta baixar outra vez se antes estava sem internet.
        .mapLatest { version -> withContext(Dispatchers.IO) { localFor(version) } }
        .stateIn(scope, SharingStarted.Eagerly, null)

    /** Prepara (corta e reduz), envia e já guarda a foto nova: não precisa baixar de volta. */
    suspend fun upload(uri: Uri): Result<Unit> = suspendRunCatching {
        val bytes = AvatarImage.prepare(context, uri)
        val version = api.putAvatar(bytes.toRequestBody(JPEG)).avatarUpdatedAt ?: return@suspendRunCatching
        withContext(Dispatchers.IO) { write(version, bytes) }
        val user = sessions.session.value?.user ?: return@suspendRunCatching
        sessions.updateUser(user.copy(avatarUpdatedAt = version))
    }

    suspend fun remove(): Result<Unit> = suspendRunCatching {
        api.deleteAvatar()
        val user = sessions.session.value?.user ?: return@suspendRunCatching
        sessions.updateUser(user.copy(avatarUpdatedAt = null))
    }

    /** null = sem conta; [NO_PHOTO] = conta sem foto. Nos dois casos, apaga o que houver. */
    private suspend fun localFor(version: String?): File? {
        if (version == null || version == NO_PHOTO) {
            dir.deleteRecursively()
            return null
        }
        val file = fileFor(version)
        if (file.isFile) return file
        // Foto trocada em outro aparelho (ou primeira vez aqui): baixa uma vez. Sem internet, fica
        // com as iniciais e tenta de novo quando o perfil for atualizado.
        return runCatching { api.avatar().use { body -> write(version, body.bytes()) } }.getOrNull()
    }

    private fun write(version: String, bytes: ByteArray): File {
        dir.mkdirs()
        val file = fileFor(version)
        val temp = File(dir, file.name + ".tmp")
        temp.writeBytes(bytes)
        temp.renameTo(file)
        dir.listFiles()?.filter { it.name != file.name }?.forEach { it.delete() }
        return file
    }

    private fun fileFor(version: String) = File(dir, "foto-${version.filter { it.isLetterOrDigit() }}.jpg")

    private companion object {
        const val NO_PHOTO = "sem-foto"
        val JPEG = "image/jpeg".toMediaType()
    }
}
