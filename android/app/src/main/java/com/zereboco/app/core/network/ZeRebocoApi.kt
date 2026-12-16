package com.zereboco.app.core.network

import okhttp3.RequestBody
import okhttp3.ResponseBody
import retrofit2.http.Body
import retrofit2.http.DELETE
import retrofit2.http.GET
import retrofit2.http.PATCH
import retrofit2.http.POST
import retrofit2.http.PUT
import retrofit2.http.Path
import retrofit2.http.Query
import retrofit2.http.Streaming
import retrofit2.http.Url

/** Rotas da API /v1 usadas pelo app. O endereço do servidor vem de [ServerConfig]. */
interface ZeRebocoApi {
    @GET("v1/categories")
    suspend fun categories(): CategoriesResponse

    /** Todas as lojas por distância, paginadas (20 por página, máx. 50). */
    @GET("v1/stores?scope=all")
    suspend fun nearbyStores(
        @Query("lat") lat: Double,
        @Query("lng") lng: Double,
        @Query("offset") offset: Int,
        @Query("limit") limit: Int,
    ): StoresResponse

    @GET("v1/stores/{id}")
    suspend fun store(
        @Path("id") id: String,
        @Query("lat") lat: Double?,
        @Query("lng") lng: Double?,
    ): StoreResponse

    /** Produtos da loja, 30 por página. `q` usa a busca do servidor (sem acento, com sinônimos). */
    @GET("v1/stores/{id}/products")
    suspend fun storeProducts(
        @Path("id") storeId: String,
        @Query("offset") offset: Int,
        @Query("category") category: String? = null,
        @Query("q") query: String? = null,
    ): ProductsResponse

    // Conta. Escritas (POST/PATCH) nunca são repetidas sozinhas (RetryInterceptor só repete GET).

    @POST("v1/auth/lookup")
    suspend fun lookup(@Body body: IdentifierRequest): LookupResponse

    @POST("v1/auth/password/login")
    suspend fun passwordLogin(@Body body: PasswordLoginRequest): SessionResponse

    @POST("v1/auth/email/start")
    suspend fun emailStart(@Body body: EmailStartRequest): EmailStartResponse

    @POST("v1/auth/email/verify")
    suspend fun emailVerify(@Body body: EmailVerifyRequest): SessionResponse

    @POST("v1/auth/password/set")
    suspend fun passwordSet(@Body body: PasswordSetRequest)

    @POST("v1/auth/logout")
    suspend fun logout()

    @GET("v1/me")
    suspend fun me(): MeResponse

    @PATCH("v1/me")
    suspend fun updateMe(@Body body: UpdateMeRequest): MeResponse

    /** Foto de perfil: JPEG até 200 KB (o app manda bem menos, ver AvatarImage). */
    @PUT("v1/me/avatar")
    suspend fun putAvatar(@Body body: RequestBody): AvatarResponse

    @Streaming
    @GET("v1/me/avatar")
    suspend fun avatar(): ResponseBody

    @DELETE("v1/me/avatar")
    suspend fun deleteAvatar()

    @GET("v1/me/addresses")
    suspend fun addresses(): AddressesResponse

    @POST("v1/me/addresses")
    suspend fun addAddress(@Body body: NewAddressRequest): IdResponse

    @DELETE("v1/me/addresses/{id}")
    suspend fun deleteAddress(@Path("id") id: String)

    /** CEP → rua, bairro, cidade (https://viacep.com.br, sem chave e sem custo). */
    @GET
    suspend fun viaCep(@Url url: String): ViaCepResponse

    // Pedidos. POST /v1/orders NUNCA é repetido sozinho: na dúvida, o app confere GET /v1/orders.

    @POST("v1/orders/quote")
    suspend fun quote(@Body body: QuoteRequest): QuoteResponse

    @POST("v1/orders")
    suspend fun createOrder(@Body body: CreateOrderRequest): CreateOrderResponse

    @GET("v1/orders")
    suspend fun orders(): OrdersResponse

    @GET("v1/orders/{id}")
    suspend fun order(@Path("id") id: String): OrderDetailResponse

    @POST("v1/orders/{id}/cancel")
    suspend fun cancelOrder(@Path("id") id: String)

    @POST("v1/orders/{id}/review")
    suspend fun reviewOrder(@Path("id") id: String, @Body body: ReviewRequest)

    // Minha loja

    @GET("v1/merchant/orders")
    suspend fun merchantOrders(): MerchantOrdersResponse

    @POST("v1/merchant/orders/{id}/status")
    suspend fun merchantSetStatus(@Path("id") id: String, @Body body: StatusRequest)

    @PATCH("v1/merchant/store")
    suspend fun merchantSetOpen(@Body body: StoreOpenRequest)
}
