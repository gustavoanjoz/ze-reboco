package com.zereboco.app.core

import com.zereboco.app.core.data.toModel
import com.zereboco.app.core.image.AvatarImage
import com.zereboco.app.core.model.Contact
import com.zereboco.app.core.model.User
import com.zereboco.app.core.network.AuthInterceptor
import com.zereboco.app.core.network.LookupResponse
import com.zereboco.app.core.network.MeResponse
import com.zereboco.app.core.network.PasswordSetRequest
import com.zereboco.app.core.network.ServerConfig
import com.zereboco.app.core.network.SessionResponse
import kotlinx.serialization.json.Json
import mockwebserver3.MockResponse
import mockwebserver3.MockWebServer
import okhttp3.Interceptor
import okhttp3.OkHttpClient
import okhttp3.Request
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class AccountTest {
    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false; coerceInputValues = true }

    @Test fun parsesEmailAndPhone() {
        assertEquals(Contact.Email("maria@exemplo.com"), Contact.parse("  Maria@Exemplo.com "))
        assertEquals(Contact.Phone("11987654321"), Contact.parse("(11) 98765-4321"))
        assertEquals(Contact.Phone("11987654321"), Contact.parse("+55 11 98765-4321"))
        assertEquals(Contact.Phone("1133334444"), Contact.parse("11 3333-4444"))
        assertNull(Contact.parse("maria@"))
        assertNull(Contact.parse("maria@exemplo"))
        assertNull(Contact.parse("ma ria@exemplo.com"))
        assertNull(Contact.parse("98765-4321"))
        assertNull(Contact.parse(""))
    }

    @Test fun formatsPhoneAndTestAdmin() {
        assertEquals("(11) 98765-4321", Contact.formatPhone("11987654321"))
        assertEquals("123", Contact.formatPhone("123"))
        assertEquals("admin@example.com", Contact.testAdmin(" Admin "))
        assertNull(Contact.testAdmin("administrador"))
    }

    @Test fun userInitialsAndContact() {
        assertEquals("MS", User("u", name = "Maria da Silva").initials)
        assertEquals("J", User("u", name = "João").initials)
        assertEquals("A", User("u", name = "Admin (teste)").initials)
        assertEquals("A", User("u", email = "ana@x.com").initials)
        assertEquals("", User("u").initials)
        assertEquals("Maria", User("u", name = " Maria da Silva").firstName)
        assertEquals("(11) 98765-4321", User("u", phone = "11987654321").contactLine)
        assertEquals("ana@x.com", User("u", email = "ana@x.com", phone = "11987654321").contactLine)
        assertTrue(User("u", role = "merchant").isMerchant)
        assertFalse(User("u", role = "customer").isMerchant)
    }

    @Test fun parsesAuthResponsesAndOmitsNulls() {
        val lookup = json.decodeFromString<LookupResponse>("""{"exists":true,"has_password":false,"kind":"email"}""")
        assertTrue(lookup.exists)
        assertEquals(false, lookup.hasPassword)
        // Formato real do servidor (expires_at em ISO); antes o app esperava número e não entrava.
        val session = json.decodeFromString<SessionResponse>("""{"token":"t0k","expires_at":"2027-01-15T02:30:00.000Z"}""")
        assertEquals("t0k", session.token)
        val me = json.decodeFromString<MeResponse>("""{"user":{"id":"u1","name":"Ana","email":"a@b.co","phone":null,"role":"customer","has_password":1}}""")
        assertEquals("u1", me.user.id)
        assertEquals(true, me.user.hasPassword)
        assertEquals(false, json.decodeFromString<MeResponse>("""{"user":{"id":"u","has_password":0}}""").user.hasPassword)
        assertEquals(null, json.decodeFromString<MeResponse>("""{"user":{"id":"u"}}""").user.hasPassword)
        // Versão da foto: muda a cada foto nova; null = sem foto.
        val withPhoto = json.decodeFromString<MeResponse>("""{"user":{"id":"u","has_avatar":true,"avatar_updated_at":"2026-12-16T12:00:00.000Z"}}""")
        assertEquals("2026-12-16T12:00:00.000Z", withPhoto.user.toModel().avatarUpdatedAt)
        assertNull(json.decodeFromString<MeResponse>("""{"user":{"id":"u","has_avatar":false,"avatar_updated_at":null}}""").user.avatarUpdatedAt)
        // Campo nulo não vai no corpo (o servidor trata ausente como "não mudar").
        assertEquals("""{"password":"segredo"}""", json.encodeToString(PasswordSetRequest.serializer(), PasswordSetRequest("segredo")))
    }

    // Interceptor do token

    private lateinit var server: MockWebServer

    @Before fun start() {
        server = MockWebServer()
        server.start()
    }

    @After fun stop() {
        server.close()
    }

    /** Faz o papel do ServerConfig: troca o host provisório pelo servidor de teste. */
    private val toMockServer = Interceptor { chain ->
        val r = chain.request()
        if (r.url.host != ServerConfig.PLACEHOLDER_HOST) return@Interceptor chain.proceed(r)
        val url = r.url.newBuilder().scheme("http").host(server.hostName).port(server.port).build()
        chain.proceed(r.newBuilder().url(url).build())
    }

    private fun client(token: String?, expired: MutableList<String>) = OkHttpClient.Builder()
        .addInterceptor(AuthInterceptor(token = { token }, onExpired = { expired += it }))
        .addInterceptor(toMockServer)
        .build()

    private fun get(client: OkHttpClient, url: String) = client.newCall(Request.Builder().url(url).build()).execute().close()

    @Test fun avatarSampleKeepsShortSideAboveTarget() {
        // Foto 4000x3000 de câmera: decodifica com 1/4 (1000x750), nunca menor que 384 no lado curto.
        assertEquals(4, AvatarImage.sampleSize(4000, 3000, 384))
        assertEquals(1, AvatarImage.sampleSize(500, 400, 384))
        assertEquals(1, AvatarImage.sampleSize(200, 200, 384))
        assertEquals(2, AvatarImage.sampleSize(800, 1600, 384))
    }

    @Test fun sendsTokenOnlyToTheApi() {
        repeat(2) { server.enqueue(MockResponse.Builder().code(200).body("{}").build()) }
        val client = client("abc", mutableListOf())
        get(client, "${ServerConfig.PLACEHOLDER_URL}v1/me")
        get(client, server.url("/foto.jpg").toString()) // CDN de fotos: nunca leva o token
        assertEquals("Bearer abc", server.takeRequest().headers["Authorization"])
        assertNull(server.takeRequest().headers["Authorization"])
    }

    @Test fun expiresSessionOn401ButNotOnWrongPassword() {
        server.enqueue(MockResponse.Builder().code(401).body("""{"error":"unauthorized"}""").build())
        server.enqueue(MockResponse.Builder().code(401).body("""{"error":"invalid_credentials"}""").build())
        val expired = mutableListOf<String>()
        val client = client("abc", expired)
        get(client, "${ServerConfig.PLACEHOLDER_URL}v1/me")
        assertEquals(listOf("abc"), expired)
        get(client, "${ServerConfig.PLACEHOLDER_URL}v1/auth/password/login")
        assertEquals(listOf("abc"), expired)
    }

    @Test fun noTokenNoHeader() {
        server.enqueue(MockResponse.Builder().code(200).body("{}").build())
        get(client(null, mutableListOf()), "${ServerConfig.PLACEHOLDER_URL}v1/categories")
        assertNull(server.takeRequest().headers["Authorization"])
    }
}
