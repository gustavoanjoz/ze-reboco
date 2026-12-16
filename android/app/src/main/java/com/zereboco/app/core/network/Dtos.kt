package com.zereboco.app.core.network

import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.descriptors.PrimitiveKind
import kotlinx.serialization.descriptors.PrimitiveSerialDescriptor
import kotlinx.serialization.descriptors.nullable
import kotlinx.serialization.encoding.Decoder
import kotlinx.serialization.encoding.Encoder
import kotlinx.serialization.json.JsonDecoder
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.intOrNull

// Formatos da API /v1 (backend/README.md). Campos novos do servidor são ignorados
// (Json { ignoreUnknownKeys = true }), e todo campo opcional tem valor padrão, para o app
// não quebrar quando o backend evoluir.

@Serializable
data class CategoryDto(val id: String, val name: String, val icon: String? = null)

@Serializable
data class CategoriesResponse(val categories: List<CategoryDto> = emptyList())

@Serializable
data class StoreDto(
    val id: String,
    val name: String,
    @SerialName("min_order_cents") val minOrderCents: Int = 0,
    @SerialName("delivery_fee_cents") val deliveryFeeCents: Int = 0,
    @SerialName("eta_minutes") val etaMinutes: Int = 0,
    @SerialName("is_open") val isOpen: Boolean = true,
    @SerialName("distance_km") val distanceKm: Double? = null,
    val district: String? = null,
    val city: String? = null,
    @SerialName("delivers_here") val deliversHere: Boolean? = null,
    @SerialName("free_delivery_over_cents") val freeDeliveryOverCents: Int? = null,
    @SerialName("brand_color") val brandColor: String? = null,
)

@Serializable
data class StoresResponse(
    val stores: List<StoreDto> = emptyList(),
    @SerialName("next_offset") val nextOffset: Int? = null,
)

@Serializable
data class StoreResponse(val store: StoreDto)

@Serializable
data class ProductDto(
    val id: String,
    @SerialName("category_id") val categoryId: String = "",
    val name: String,
    val description: String? = null,
    val brand: String? = null,
    val unit: String = "un",
    @SerialName("price_cents") val priceCents: Int,
    @SerialName("stock_qty") val stockQty: Int? = null,
    @SerialName("image_key") val imageKey: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
)

@Serializable
data class ProductsResponse(
    val products: List<ProductDto> = emptyList(),
    @SerialName("next_offset") val nextOffset: Int? = null,
)

@Serializable
data class ErrorBody(val error: String? = null)

// Conta e entrada (/v1/auth, /v1/me)

@Serializable
data class IdentifierRequest(val identifier: String)

@Serializable
data class LookupResponse(
    val exists: Boolean = false,
    @SerialName("has_password") val hasPassword: Boolean? = null,
    val kind: String? = null,
)

@Serializable
data class PasswordLoginRequest(val identifier: String, val password: String)

@Serializable
data class SessionResponse(val token: String, @SerialName("expires_at") val expiresAt: String? = null)

@Serializable
data class EmailStartRequest(val email: String)

@Serializable
data class EmailStartResponse(val sent: Boolean = true, @SerialName("dev_code") val devCode: String? = null)

@Serializable
data class EmailVerifyRequest(val email: String, val code: String)

@Serializable
data class PasswordSetRequest(val password: String, val name: String? = null, val phone: String? = null)

@Serializable
data class UpdateMeRequest(val name: String? = null, val phone: String? = null)

@Serializable
data class UserDto(
    val id: String,
    val name: String? = null,
    val email: String? = null,
    val phone: String? = null,
    val role: String? = null,
    // O D1 (SQLite) devolve 1/0 em vez de true/false nesse campo.
    @Serializable(with = FlexibleBooleanSerializer::class)
    @SerialName("has_password") val hasPassword: Boolean? = null,
    /** Muda a cada foto nova: serve de versão da foto (null = sem foto). */
    @SerialName("avatar_updated_at") val avatarUpdatedAt: String? = null,
)

@Serializable
data class AvatarResponse(@SerialName("avatar_updated_at") val avatarUpdatedAt: String? = null)

@Serializable
data class MeResponse(val user: UserDto)

/** Aceita true/false, 1/0 e "true"/"1" (o SQLite não tem tipo booleano). */
object FlexibleBooleanSerializer : KSerializer<Boolean?> {
    override val descriptor = PrimitiveSerialDescriptor("FlexibleBoolean", PrimitiveKind.BOOLEAN).nullable

    override fun deserialize(decoder: Decoder): Boolean? {
        val element = (decoder as? JsonDecoder)?.decodeJsonElement() ?: return decoder.decodeBoolean()
        val primitive = element as? JsonPrimitive ?: return null
        if (primitive is JsonNull) return null
        primitive.booleanOrNull?.let { return it }
        primitive.intOrNull?.let { return it != 0 }
        return primitive.content.equals("true", ignoreCase = true)
    }

    override fun serialize(encoder: Encoder, value: Boolean?) {
        if (value == null) encoder.encodeNull() else encoder.encodeBoolean(value)
    }
}

// Endereços (/v1/me/addresses) e CEP (ViaCEP, serviço público e gratuito)

@Serializable
data class AddressDto(
    val id: String,
    val label: String? = null,
    val street: String = "",
    val number: String = "",
    val complement: String? = null,
    val district: String = "",
    val city: String = "",
    val state: String = "",
    val cep: String = "",
    val lat: Double? = null,
    val lng: Double? = null,
    @SerialName("recipient_name") val recipientName: String? = null,
    @SerialName("recipient_phone") val recipientPhone: String? = null,
    val reference: String? = null,
    @SerialName("place_type") val placeType: String? = null,
)

@Serializable
data class AddressesResponse(val addresses: List<AddressDto> = emptyList())

@Serializable
data class NewAddressRequest(
    val label: String,
    val street: String,
    val number: String,
    val complement: String? = null,
    val district: String,
    val city: String,
    val state: String,
    val cep: String,
    val lat: Double,
    val lng: Double,
    @SerialName("recipient_name") val recipientName: String? = null,
    @SerialName("recipient_phone") val recipientPhone: String? = null,
    val reference: String? = null,
    @SerialName("place_type") val placeType: String,
)

@Serializable
data class IdResponse(val id: String)

@Serializable
data class ViaCepResponse(
    val cep: String? = null,
    val logradouro: String? = null,
    val bairro: String? = null,
    val localidade: String? = null,
    val uf: String? = null,
    // ViaCEP responde 200 com {"erro": true} (ou "true") quando o CEP não existe.
    @Serializable(with = FlexibleBooleanSerializer::class)
    val erro: Boolean? = null,
)

// Pedidos (/v1/orders). Valores sempre calculados no servidor; o app só mostra.

@Serializable
data class OrderItemInput(@SerialName("product_id") val productId: String, val qty: Int)

@Serializable
data class QuoteRequest(
    @SerialName("store_id") val storeId: String,
    @SerialName("address_id") val addressId: String,
    val items: List<OrderItemInput>,
)

@Serializable
data class QuoteDto(
    @SerialName("subtotal_cents") val subtotalCents: Int = 0,
    @SerialName("delivery_fee_cents") val deliveryFeeCents: Int = 0,
    @SerialName("total_cents") val totalCents: Int = 0,
    val vehicle: String? = null,
    @SerialName("eta_minutes") val etaMinutes: Int? = null,
    @SerialName("promised_at") val promisedAt: String? = null,
    @SerialName("distance_km") val distanceKm: Double? = null,
    @SerialName("min_order_cents") val minOrderCents: Int = 0,
    @SerialName("free_delivery_over_cents") val freeDeliveryOverCents: Int? = null,
    @SerialName("missing_for_free_delivery_cents") val missingForFreeDeliveryCents: Int? = null,
    @SerialName("out_of_stock") val outOfStock: List<String> = emptyList(),
    val problems: List<String> = emptyList(),
)

@Serializable
data class QuoteResponse(val quote: QuoteDto)

@Serializable
data class CreateOrderRequest(
    @SerialName("store_id") val storeId: String,
    @SerialName("address_id") val addressId: String,
    @SerialName("payment_method") val paymentMethod: String,
    @SerialName("substitution_policy") val substitutionPolicy: String,
    val items: List<OrderItemInput>,
    @SerialName("change_for_cents") val changeForCents: Int? = null,
    val notes: String? = null,
)

@Serializable
data class CreateOrderResponse(
    val id: String,
    val status: String = "placed",
    @SerialName("total_cents") val totalCents: Int = 0,
    @SerialName("promised_at") val promisedAt: String? = null,
)

@Serializable
data class OrderSummaryDto(
    val id: String,
    @SerialName("store_id") val storeId: String = "",
    @SerialName("store_name") val storeName: String? = null,
    val status: String = "placed",
    @SerialName("total_cents") val totalCents: Int = 0,
    @SerialName("promised_at") val promisedAt: String? = null,
    @SerialName("delivered_at") val deliveredAt: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    val rating: Int? = null,
)

@Serializable
data class OrdersResponse(val orders: List<OrderSummaryDto> = emptyList())

@Serializable
data class OrderLineDto(
    @SerialName("product_id") val productId: String = "",
    val name: String = "",
    val unit: String = "un",
    @SerialName("unit_price_cents") val unitPriceCents: Int = 0,
    val qty: Int = 1,
)

@Serializable
data class OrderEventDto(val status: String, @SerialName("created_at") val createdAt: String? = null)

@Serializable
data class OrderReviewDto(val rating: Int = 0, val comment: String? = null)

@Serializable
data class DeliveryAddressDto(
    val street: String? = null,
    val number: String? = null,
    val complement: String? = null,
    val district: String? = null,
    val city: String? = null,
    val state: String? = null,
    val reference: String? = null,
    @SerialName("recipient_name") val recipientName: String? = null,
)

@Serializable
data class OrderDetailDto(
    val id: String,
    @SerialName("store_id") val storeId: String = "",
    @SerialName("store_name") val storeName: String? = null,
    val status: String = "placed",
    @SerialName("subtotal_cents") val subtotalCents: Int = 0,
    @SerialName("delivery_fee_cents") val deliveryFeeCents: Int = 0,
    @SerialName("total_cents") val totalCents: Int = 0,
    @SerialName("payment_method") val paymentMethod: String? = null,
    @SerialName("change_for_cents") val changeForCents: Int? = null,
    val notes: String? = null,
    @SerialName("promised_at") val promisedAt: String? = null,
    @SerialName("delivered_at") val deliveredAt: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    val vehicle: String? = null,
    @SerialName("substitution_policy") val substitutionPolicy: String? = null,
    @SerialName("delivery_address") val deliveryAddress: DeliveryAddressDto? = null,
    @Serializable(with = FlexibleBooleanSerializer::class)
    @SerialName("on_time") val onTime: Boolean? = null,
    val items: List<OrderLineDto> = emptyList(),
    val events: List<OrderEventDto> = emptyList(),
    val review: OrderReviewDto? = null,
)

@Serializable
data class OrderDetailResponse(val order: OrderDetailDto)

@Serializable
data class ReviewRequest(val rating: Int, val comment: String? = null)

/** Mensagem do WebSocket /v1/orders/:id/live. */
@Serializable
data class LiveStatusDto(@SerialName("order_id") val orderId: String? = null, val status: String, val at: String? = null)

// Minha loja (lojista: role merchant)

@Serializable
data class MerchantOrderDto(
    val id: String,
    val status: String = "placed",
    @SerialName("total_cents") val totalCents: Int = 0,
    @SerialName("payment_method") val paymentMethod: String? = null,
    val vehicle: String? = null,
    @SerialName("substitution_policy") val substitutionPolicy: String? = null,
    @SerialName("promised_at") val promisedAt: String? = null,
    @SerialName("delivered_at") val deliveredAt: String? = null,
    @SerialName("created_at") val createdAt: String? = null,
    @SerialName("open_issues") val openIssues: Int = 0,
)

@Serializable
data class MerchantOrdersResponse(val orders: List<MerchantOrderDto> = emptyList())

@Serializable
data class StatusRequest(val status: String)

@Serializable
data class StoreOpenRequest(@SerialName("is_open") val isOpen: Boolean)
