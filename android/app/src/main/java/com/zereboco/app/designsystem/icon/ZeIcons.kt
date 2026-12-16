package com.zereboco.app.designsystem.icon

import androidx.annotation.DrawableRes
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.LocalContentColor
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.zereboco.app.R

/**
 * Ícones Phosphor (MIT) como vetores do Android em res/drawable/ic_ph_*.xml: só os usados
 * entram no APK, sem biblioteca de ícones. Para adicionar: tools/phosphor-para-vetor.py.
 */
object ZeIcons {
    @DrawableRes val Home = R.drawable.ic_ph_house
    @DrawableRes val HomeFill = R.drawable.ic_ph_house_fill
    @DrawableRes val Search = R.drawable.ic_ph_magnifying_glass
    @DrawableRes val Cart = R.drawable.ic_ph_shopping_cart
    @DrawableRes val CartFill = R.drawable.ic_ph_shopping_cart_fill
    @DrawableRes val Orders = R.drawable.ic_ph_receipt
    @DrawableRes val OrdersFill = R.drawable.ic_ph_receipt_fill
    @DrawableRes val User = R.drawable.ic_ph_user
    @DrawableRes val UserCircle = R.drawable.ic_ph_user_circle
    @DrawableRes val MapPin = R.drawable.ic_ph_map_pin
    @DrawableRes val MapPinFill = R.drawable.ic_ph_map_pin_fill
    @DrawableRes val CaretDown = R.drawable.ic_ph_caret_down
    @DrawableRes val CaretRight = R.drawable.ic_ph_caret_right
    @DrawableRes val Back = R.drawable.ic_ph_arrow_left
    @DrawableRes val Close = R.drawable.ic_ph_x
    @DrawableRes val WifiSlash = R.drawable.ic_ph_wifi_slash
    @DrawableRes val CloudSlash = R.drawable.ic_ph_cloud_slash
    @DrawableRes val Retry = R.drawable.ic_ph_arrow_clockwise
    @DrawableRes val Store = R.drawable.ic_ph_storefront
    @DrawableRes val StoreFill = R.drawable.ic_ph_storefront_fill
    @DrawableRes val Package = R.drawable.ic_ph_package
    @DrawableRes val Clock = R.drawable.ic_ph_clock
    @DrawableRes val Lightning = R.drawable.ic_ph_lightning
    @DrawableRes val LightningFill = R.drawable.ic_ph_lightning_fill
    @DrawableRes val Motorcycle = R.drawable.ic_ph_motorcycle
    @DrawableRes val Truck = R.drawable.ic_ph_truck
    @DrawableRes val Plus = R.drawable.ic_ph_plus
    @DrawableRes val Minus = R.drawable.ic_ph_minus
    @DrawableRes val Trash = R.drawable.ic_ph_trash
    @DrawableRes val Camera = R.drawable.ic_ph_camera
    @DrawableRes val Warning = R.drawable.ic_ph_warning_circle
    @DrawableRes val WarningFill = R.drawable.ic_ph_warning_circle_fill
    @DrawableRes val Check = R.drawable.ic_ph_check_circle
    @DrawableRes val CheckFill = R.drawable.ic_ph_check_circle_fill
    @DrawableRes val Info = R.drawable.ic_ph_info
    @DrawableRes val Moon = R.drawable.ic_ph_moon
    @DrawableRes val Sun = R.drawable.ic_ph_sun
    @DrawableRes val Auto = R.drawable.ic_ph_circle_half
    @DrawableRes val Gear = R.drawable.ic_ph_gear
    @DrawableRes val SignOut = R.drawable.ic_ph_sign_out
    @DrawableRes val AllCategories = R.drawable.ic_ph_squares_four_fill
    @DrawableRes val Sad = R.drawable.ic_ph_smiley_sad
    @DrawableRes val Hourglass = R.drawable.ic_ph_hourglass_medium
    @DrawableRes val SignalLow = R.drawable.ic_ph_cell_signal_low
    @DrawableRes val Tag = R.drawable.ic_ph_tag
    @DrawableRes val Star = R.drawable.ic_ph_star
    @DrawableRes val StarFill = R.drawable.ic_ph_star_fill
    @DrawableRes val Filter = R.drawable.ic_ph_funnel
    @DrawableRes val Eye = R.drawable.ic_ph_eye
    @DrawableRes val EyeSlash = R.drawable.ic_ph_eye_slash
    @DrawableRes val Envelope = R.drawable.ic_ph_envelope
    @DrawableRes val Google = R.drawable.ic_ph_google_logo
    @DrawableRes val Apple = R.drawable.ic_ph_apple_logo
}

/** Ícone Phosphor com a cor do conteúdo (ou [tint]). Decorativo se [contentDescription] for null. */
@Composable
fun ZeIcon(
    @DrawableRes icon: Int,
    contentDescription: String?,
    modifier: Modifier = Modifier,
    size: Dp = 24.dp,
    tint: Color = LocalContentColor.current,
) {
    Icon(
        painter = painterResource(icon),
        contentDescription = contentDescription,
        modifier = modifier.size(size),
        tint = tint,
    )
}
