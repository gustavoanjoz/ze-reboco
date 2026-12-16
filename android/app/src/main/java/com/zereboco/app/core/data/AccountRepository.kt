package com.zereboco.app.core.data

import com.zereboco.app.core.model.User
import com.zereboco.app.core.network.AppError
import com.zereboco.app.core.network.EmailStartRequest
import com.zereboco.app.core.network.EmailVerifyRequest
import com.zereboco.app.core.network.IdentifierRequest
import com.zereboco.app.core.network.PasswordLoginRequest
import com.zereboco.app.core.network.PasswordSetRequest
import com.zereboco.app.core.network.UpdateMeRequest
import com.zereboco.app.core.network.UserDto
import com.zereboco.app.core.network.ZeRebocoApi
import com.zereboco.app.core.session.Session
import com.zereboco.app.core.session.SessionStore
import kotlinx.coroutines.flow.StateFlow
import javax.inject.Inject
import javax.inject.Singleton

/** Resultado de "existe conta com esse e-mail ou celular?". */
enum class LookupResult { HasPassword, NeedsSignUp }

/**
 * Entrar, cadastro e perfil (API /v1). Mesmo fluxo dos apps iOS e RN:
 * contato → (existe com senha) senha | (não existe) código no e-mail → nome → senha.
 * Nada aqui repete pedido de escrita sozinho: quem decide tentar de novo é a pessoa.
 */
@Singleton
class AccountRepository @Inject constructor(
    private val api: ZeRebocoApi,
    private val sessions: SessionStore,
) {
    val session: StateFlow<Session?> = sessions.session

    suspend fun lookup(identifier: String): Result<LookupResult> = suspendRunCatching {
        val r = api.lookup(IdentifierRequest(identifier))
        // Conta antiga criada só com código (sem senha) segue pelo cadastro, que define a senha.
        if (r.exists && (r.hasPassword ?: true)) LookupResult.HasPassword else LookupResult.NeedsSignUp
    }

    suspend fun passwordLogin(identifier: String, password: String): Result<User?> = suspendRunCatching {
        adopt(api.passwordLogin(PasswordLoginRequest(identifier, password)).token)
    }

    /** Pede o código no e-mail. Com o servidor em modo de teste, ele volta na resposta. */
    suspend fun startEmailCode(email: String): Result<String?> = suspendRunCatching {
        api.emailStart(EmailStartRequest(email)).devCode
    }

    suspend fun verifyEmailCode(email: String, code: String): Result<User?> = suspendRunCatching {
        adopt(api.emailVerify(EmailVerifyRequest(email, code)).token)
    }

    /** Fim do cadastro: grava senha, nome e celular na conta que acabou de entrar pelo código. */
    suspend fun finishSignUp(password: String, name: String, phone: String?): Result<User?> = suspendRunCatching {
        api.passwordSet(PasswordSetRequest(password = password, name = name, phone = phone))
        refreshNow()
    }

    suspend fun updateProfile(name: String, phone: String?): Result<User> = suspendRunCatching {
        val user = api.updateMe(UpdateMeRequest(name = name, phone = phone)).user.toModel()
        sessions.updateUser(user)
        user
    }

    /** Atualiza o perfil guardado. Sem internet, fica a cópia do aparelho; 401 já apaga a sessão no interceptor. */
    suspend fun refreshProfile(): Result<User?> = suspendRunCatching { refreshNow() }

    /** Sai: avisa o servidor se der (sem esperar internet) e apaga a sessão do aparelho sempre. */
    suspend fun logout() {
        if (sessions.token() != null) suspendRunCatching { api.logout() }
        sessions.clear()
    }

    /** Troca de servidor: a sessão do servidor antigo não vale no novo. */
    suspend fun forgetSession() = sessions.clear()

    private suspend fun adopt(token: String): User? {
        sessions.save(token, null)
        return refreshNow()
    }

    private suspend fun refreshNow(): User? {
        if (sessions.token() == null) return null
        return try {
            api.me().user.toModel().also { sessions.updateUser(it) }
        } catch (e: Exception) {
            // Entrou mas o perfil não veio (rede caiu no meio): a sessão vale, o perfil vem depois.
            if (AppError.from(e).isConnectivity) null else throw e
        }
    }
}

fun UserDto.toModel() = User(
    id = id,
    name = name,
    email = email,
    phone = phone,
    role = role,
    hasPassword = hasPassword ?: false,
    avatarUpdatedAt = avatarUpdatedAt,
)
