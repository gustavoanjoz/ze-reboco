package com.zereboco.app.core.model

import com.zereboco.app.core.util.Masks
import kotlinx.serialization.Serializable

/** Conta no servidor (GET /v1/me). Guardada no aparelho junto com a sessão. */
@Serializable
data class User(
    val id: String,
    val name: String? = null,
    val email: String? = null,
    val phone: String? = null,
    val role: String? = null,
    val hasPassword: Boolean = false,
    /** Versão da foto de perfil no servidor (null = sem foto). */
    val avatarUpdatedAt: String? = null,
) {
    val isMerchant: Boolean get() = role == "merchant" || role == "admin"

    val firstName: String? get() = name?.trim()?.split(' ')?.firstOrNull()?.takeIf { it.isNotEmpty() }

    /** Iniciais para o avatar ("Maria Souza" → "MS"). */
    val initials: String
        get() {
            // Só palavras que começam com letra: "Admin (teste)" vira "A", não "A(".
            val parts = name?.trim()?.split(Regex("\\s+"))?.filter { it.firstOrNull()?.isLetter() == true }.orEmpty()
            val letters = when {
                parts.size >= 2 -> "${parts.first().first()}${parts.last().first()}"
                parts.size == 1 -> parts.first().take(1)
                else -> email?.take(1).orEmpty()
            }
            return letters.uppercase()
        }

    /** O que aparece embaixo do nome: e-mail, ou o celular formatado. */
    val contactLine: String? get() = email?.takeIf { it.isNotBlank() } ?: phone?.let(Contact::formatPhone)
}

/** O que a pessoa digitou em "E-mail ou celular" (mesmas regras dos apps iOS e RN). */
sealed interface Contact {
    val value: String

    data class Email(override val value: String) : Contact
    data class Phone(override val value: String) : Contact

    companion object {
        fun parse(raw: String): Contact? {
            val text = raw.trim()
            if ('@' in text) {
                val parts = text.lowercase().split('@')
                if (parts.size != 2 || parts[0].isEmpty() || '.' !in parts[1] || parts[1].startsWith('.') || parts[1].endsWith('.')) return null
                if (text.any { it.isWhitespace() }) return null
                return Email(text.lowercase())
            }
            val digits = Masks.phoneDigits(text)
            return if (digits.length == 10 || digits.length == 11) Phone(digits) else null
        }

        /** "11987654321" → "(11) 98765-4321". */
        fun formatPhone(raw: String): String {
            val d = Masks.phoneDigits(raw)
            return if (d.length == 10 || d.length == 11) Masks.phone(d) else raw
        }

        /**
         * SÓ PARA TESTE (pedido do Gustavo, igual iOS e RN): "admin" entra na conta de teste do
         * servidor (admin@example.com, senha 123456). Apagar antes de abrir para clientes.
         */
        const val TEST_ADMIN_USER = "admin"
        const val TEST_ADMIN_EMAIL = "admin@example.com"

        fun testAdmin(typed: String): String? = if (typed.trim().equals(TEST_ADMIN_USER, ignoreCase = true)) TEST_ADMIN_EMAIL else null
    }
}
