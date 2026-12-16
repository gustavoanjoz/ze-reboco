package com.zereboco.app.ui.home

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyRow
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.hilt.lifecycle.viewmodel.compose.hiltViewModel
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.paging.LoadState
import androidx.paging.compose.LazyPagingItems
import androidx.paging.compose.collectAsLazyPagingItems
import androidx.paging.compose.itemContentType
import androidx.paging.compose.itemKey
import com.zereboco.app.core.model.Address
import com.zereboco.app.core.model.Category
import com.zereboco.app.core.model.Product
import com.zereboco.app.core.model.Store
import com.zereboco.app.core.network.toAppError
import com.zereboco.app.designsystem.component.CategoryTile
import com.zereboco.app.designsystem.component.ErrorMessage
import com.zereboco.app.designsystem.component.LightStatusBarIcons
import com.zereboco.app.designsystem.component.PagingFooter
import com.zereboco.app.designsystem.component.SectionTitle
import com.zereboco.app.designsystem.component.StaleDataNotice
import com.zereboco.app.designsystem.component.StatusMessage
import com.zereboco.app.designsystem.component.UserAvatar
import com.zereboco.app.designsystem.icon.ZeIcon
import com.zereboco.app.designsystem.icon.ZeIcons
import com.zereboco.app.designsystem.theme.Bricolage
import com.zereboco.app.designsystem.theme.MinTouch
import com.zereboco.app.designsystem.theme.Spacing
import com.zereboco.app.designsystem.theme.ZeTheme
import com.zereboco.app.ui.catalog.ProductCard
import com.zereboco.app.ui.catalog.StoreRow
import com.zereboco.app.ui.catalog.StoreRowSkeleton
import com.zereboco.app.ui.shell.LocalConnectivity
import java.io.File

/**
 * Aba Início: topo laranja (ZB · endereço · conta), categorias 2x5 com "Todas" por último e
 * "Lojas perto de você" (paginadas, 20 por vez, guardadas no aparelho).
 * Banners e vitrines de produtos entram no lote 2.
 */
@Composable
fun HomeScreen(
    contentPadding: PaddingValues,
    onOpenStore: (String) -> Unit,
    onOpenProduct: (productId: String, storeId: String) -> Unit,
    onOpenCategory: (id: String, name: String, storeId: String?) -> Unit,
    onOpenAllCategories: () -> Unit,
    onOpenAccount: () -> Unit,
    onOpenAddresses: () -> Unit,
    viewModel: HomeViewModel = hiltViewModel(),
) {
    LightStatusBarIcons()
    val categories by viewModel.categories.collectAsStateWithLifecycle()
    val userInitials by viewModel.userInitials.collectAsStateWithLifecycle()
    val userPhoto by viewModel.userPhoto.collectAsStateWithLifecycle()
    val address by viewModel.address.collectAsStateWithLifecycle()
    val stores = viewModel.stores.collectAsLazyPagingItems()
    val connectivity = LocalConnectivity.current
    var userRefreshing by rememberSaveable { mutableStateOf(false) }

    val refresh = stores.loadState.refresh
    LaunchedEffect(refresh) {
        if (refresh !is LoadState.Loading) userRefreshing = false
    }

    // A internet voltou e a última tentativa falhou: tenta de novo sozinho.
    LaunchedEffect(connectivity.isOnline) {
        if (connectivity.isOnline && (refresh is LoadState.Error || stores.loadState.append is LoadState.Error)) {
            stores.retry()
            viewModel.refreshCategories()
        }
    }

    // Loja da Início para as categorias: a primeira aberta que entrega no ponto.
    val homeStoreId by viewModel.homeStoreId.collectAsStateWithLifecycle()
    val homeStore by viewModel.homeStore.collectAsStateWithLifecycle()
    val shelves by viewModel.shelves.collectAsStateWithLifecycle()

    PullToRefreshBox(
        isRefreshing = userRefreshing,
        onRefresh = {
            userRefreshing = true
            stores.refresh()
            viewModel.refreshCategories()
            viewModel.refreshShelves()
        },
        modifier = Modifier.fillMaxSize(),
    ) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(bottom = contentPadding.calculateBottomPadding() + Spacing.lg),
        ) {
            item(key = "topo", contentType = "topo") { HomeHeader(address = address, userInitials = userInitials, userPhoto = userPhoto, onOpenAccount = onOpenAccount, onOpenAddresses = onOpenAddresses) }
            item(key = "categorias", contentType = "categorias") {
                CategoryGrid(
                    categories = categories,
                    onOpen = { onOpenCategory(it.id, it.name, homeStoreId) },
                    onOpenAll = onOpenAllCategories,
                )
            }
            shelf("destaques", "Destaques", shelves.featured, homeStore, onOpenProduct)
            shelf("ate-20", "Até R$ 20", shelves.upTo20, homeStore, onOpenProduct)
            item(key = "lojas-titulo", contentType = "titulo") {
                SectionTitle("Lojas perto de você", Modifier.padding(top = Spacing.lg, bottom = Spacing.sm))
            }
            storesSection(stores, onOpenStore)
        }
    }
}

/** Vitrine horizontal de produtos (some se estiver vazia). */
private fun LazyListScope.shelf(
    key: String,
    title: String,
    products: List<Product>,
    store: Store?,
    onOpenProduct: (String, String) -> Unit,
) {
    if (products.isEmpty()) return
    item(key = key, contentType = "vitrine") {
        Column(Modifier.padding(top = Spacing.lg), verticalArrangement = Arrangement.spacedBy(Spacing.md)) {
            SectionTitle(title)
            LazyRow(
                contentPadding = PaddingValues(horizontal = Spacing.md),
                horizontalArrangement = Arrangement.spacedBy(Spacing.md),
            ) {
                items(products, key = { it.id }, contentType = { "produto" }) { product ->
                    ProductCard(
                        product,
                        onClick = { onOpenProduct(product.id, product.storeId) },
                        storeName = store?.name,
                        storeColor = store?.brandColor,
                        modifier = Modifier.width(148.dp),
                    )
                }
            }
        }
    }
}

private fun LazyListScope.storesSection(stores: LazyPagingItems<Store>, onOpenStore: (String) -> Unit) {
    val refresh = stores.loadState.refresh
    val empty = stores.itemCount == 0
    when {
        empty && refresh is LoadState.Loading -> items(5, contentType = { "esqueleto" }) { StoreRowSkeleton() }
        empty && refresh is LoadState.Error -> item(key = "lojas-erro") {
            ErrorMessage(refresh.error.toAppError(), onRetry = stores::retry)
        }
        empty && refresh is LoadState.NotLoading && stores.loadState.append.endOfPaginationReached -> item(key = "lojas-vazio") {
            StatusMessage(
                icon = ZeIcons.Store,
                title = "Nenhuma loja por perto ainda",
                message = "Estamos chegando no seu bairro. Puxe para atualizar ou volte mais tarde.",
                actionLabel = "Atualizar",
                onAction = stores::refresh,
            )
        }
        !empty && refresh is LoadState.Error -> item(key = "lojas-aviso") {
            StaleDataNotice(
                message = if (refresh.error.toAppError().isConnectivity) {
                    "Sem conexão. Mostrando as lojas salvas no aparelho."
                } else {
                    "Não deu para atualizar. Mostrando as lojas salvas."
                },
                onRetry = stores::retry,
                modifier = Modifier.padding(horizontal = Spacing.md, vertical = Spacing.xs),
            )
        }
    }

    items(
        count = stores.itemCount,
        key = stores.itemKey { it.id },
        contentType = stores.itemContentType { "loja" },
    ) { index ->
        val store = stores[index] ?: return@items
        Column {
            StoreRow(store, onClick = { onOpenStore(store.id) })
            if (index < stores.itemCount - 1) {
                HorizontalDivider(Modifier.padding(start = 80.dp), color = MaterialTheme.colorScheme.outlineVariant)
            }
        }
    }

    val append = stores.loadState.append
    if (!empty && (append is LoadState.Loading || append is LoadState.Error)) {
        item(key = "lojas-rodape", contentType = "rodape") {
            PagingFooter(
                loading = append is LoadState.Loading,
                error = (append as? LoadState.Error)?.error?.toAppError(),
                onRetry = stores::retry,
            )
        }
    }
}

/** Topo laranja da marca que se apaga até a cor do fundo. */
@Composable
private fun HomeHeader(address: Address?, userInitials: String?, userPhoto: File?, onOpenAccount: () -> Unit, onOpenAddresses: () -> Unit) {
    val colors = ZeTheme.colors
    val canvas = MaterialTheme.colorScheme.surface
    val pill = Color.White.copy(alpha = 0.2f)
    Box(
        Modifier
            .fillMaxWidth()
            .background(
                Brush.verticalGradient(
                    0f to colors.brandDeep,
                    0.5f to colors.brand,
                    0.72f to colors.brand,
                    1f to canvas,
                ),
            ),
    ) {
        Column(
            Modifier
                .statusBarsPadding()
                .padding(top = Spacing.sm, bottom = Spacing.xl),
            verticalArrangement = Arrangement.spacedBy(Spacing.md),
        ) {
            Row(
                Modifier.padding(horizontal = Spacing.md),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Spacing.sm),
            ) {
                Text(
                    "ZB",
                    color = Color.White,
                    fontFamily = Bricolage,
                    fontWeight = FontWeight.ExtraBold,
                    fontSize = 24.sp,
                    modifier = Modifier.semantics {
                        heading()
                        contentDescription = "Zé Reboco"
                    },
                )
                Box(Modifier.weight(1f), contentAlignment = Alignment.Center) {
                    val place = address?.shortLine?.takeIf { it.isNotBlank() } ?: "Informe seu endereço"
                    Row(
                        Modifier
                            .heightIn(min = MinTouch)
                            .clip(CircleShape)
                            .background(pill)
                            .clickable(onClick = onOpenAddresses)
                            .clearAndSetSemantics {
                                contentDescription = if (address == null) "Informe seu endereço de entrega" else "Entregar em $place. Trocar endereço"
                                role = Role.Button
                            }
                            .padding(horizontal = Spacing.md),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Spacing.xs),
                    ) {
                        ZeIcon(ZeIcons.MapPinFill, contentDescription = null, size = 16.dp, tint = Color.White)
                        Text(
                            place,
                            style = MaterialTheme.typography.titleSmall,
                            color = Color.White,
                            maxLines = 1,
                            overflow = TextOverflow.Ellipsis,
                            modifier = Modifier.weight(1f, fill = false),
                        )
                        ZeIcon(ZeIcons.CaretDown, contentDescription = null, size = 14.dp, tint = Color.White)
                    }
                }
                UserAvatar(
                    initials = userInitials.orEmpty(),
                    photo = userPhoto,
                    size = MinTouch,
                    onBrand = true,
                    modifier = Modifier
                        .border(1.5.dp, Color.White.copy(alpha = 0.6f), CircleShape)
                        .clip(CircleShape)
                        .clickable(onClick = onOpenAccount)
                        .clearAndSetSemantics {
                            contentDescription = if (userInitials == null) "Sua conta, você não entrou" else "Sua conta"
                            role = Role.Button
                        },
                )
            }
            Column(Modifier.padding(horizontal = Spacing.md), verticalArrangement = Arrangement.spacedBy(Spacing.xs)) {
                Text(
                    "O material que falta, em minutos",
                    style = MaterialTheme.typography.headlineSmall,
                    color = Color.White,
                )
                Text(
                    "Lojas do seu bairro entregam na sua casa ou na obra.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = Color.White.copy(alpha = 0.92f),
                )
            }
        }
    }
}

/** Categorias em 2 linhas de 5 (3 colunas com letra bem grande), "Todas" por último. */
@Composable
private fun CategoryGrid(categories: List<Category>, onOpen: (Category) -> Unit, onOpenAll: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(Spacing.sm)) {
        SectionTitle("Categorias")
        BoxWithConstraints(Modifier.fillMaxWidth().padding(top = Spacing.sm)) {
            val fontScale = LocalDensity.current.fontScale
            val columns = if (fontScale > 1.5f) 3 else 5
            val gap = Spacing.sm
            val cell = (maxWidth - Spacing.md * 2 - gap * (columns - 1)) / columns
            val shown = categories.take(columns * 2 - 1)
            val cells: List<Category?> = shown + null // null = "Todas"
            // Cada coluna inclui o espaço entre os quadrados, para o nome usar essa largura também
            // ("Ferramentas" não cabe só na largura do quadrado num celular de 360 dp).
            Column(Modifier.padding(horizontal = Spacing.md - gap / 2), verticalArrangement = Arrangement.spacedBy(Spacing.md)) {
                cells.chunked(columns).forEach { row ->
                    Row {
                        row.forEach { category ->
                            Column(
                                Modifier
                                    .width(cell + gap)
                                    .clickable { if (category != null) onOpen(category) else onOpenAll() }
                                    .clearAndSetSemantics {
                                        contentDescription = category?.name ?: "Todas as categorias"
                                        role = Role.Button
                                    },
                                horizontalAlignment = Alignment.CenterHorizontally,
                                verticalArrangement = Arrangement.spacedBy(Spacing.xs),
                            ) {
                                if (category != null) {
                                    CategoryTile(category.id, category.name, size = cell)
                                } else {
                                    Box(
                                        Modifier
                                            .size(cell)
                                            .background(MaterialTheme.colorScheme.surfaceContainerHigh, MaterialTheme.shapes.large),
                                        contentAlignment = Alignment.Center,
                                    ) {
                                        ZeIcon(ZeIcons.AllCategories, contentDescription = null, size = cell * 0.42f, tint = MaterialTheme.colorScheme.onSurfaceVariant)
                                    }
                                }
                                // Diminui a letra até caber ("Ferramentas" sem quebrar no meio da palavra).
                                BasicText(
                                    category?.name ?: "Todas",
                                    style = MaterialTheme.typography.labelSmall.copy(
                                        textAlign = TextAlign.Center,
                                        letterSpacing = (-0.2).sp,
                                        color = MaterialTheme.colorScheme.onSurface,
                                    ),
                                    maxLines = 2,
                                    overflow = TextOverflow.Ellipsis,
                                    autoSize = TextAutoSize.StepBased(minFontSize = 8.sp, maxFontSize = 11.sp, stepSize = 0.5.sp),
                                    modifier = Modifier.fillMaxWidth(),
                                )
                            }
                        }
                    }
                }
            }
        }
        Spacer(Modifier.height(Spacing.xs))
    }
}
