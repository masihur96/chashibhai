import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../account/presentation/state/app_state_provider.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../data/models/advertisement_model.dart';
import '../utils/advertisement_navigation_helper.dart';

/// Auto-scrolling, role-aware advertisement banner carousel for
/// Buyer, Farmer, and Guest marketplace views.
class AdvertisementBannerCarousel extends StatefulWidget {
  final List<AdvertisementModel> advertisements;
  final bool isLoading;
  final bool compact;
  final bool onDarkBackground;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onAfterNavigate;

  const AdvertisementBannerCarousel({
    super.key,
    required this.advertisements,
    this.isLoading = false,
    this.compact = false,
    this.onDarkBackground = false,
    this.padding = EdgeInsets.zero,
    this.onAfterNavigate,
  });

  @override
  State<AdvertisementBannerCarousel> createState() =>
      _AdvertisementBannerCarouselState();
}

class _AdvertisementBannerCarouselState
    extends State<AdvertisementBannerCarousel> {
  late final PageController _pageController;
  Timer? _autoPlayTimer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 1.0);
    _restartAutoPlay();
  }

  @override
  void didUpdateWidget(covariant AdvertisementBannerCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.advertisements.length != widget.advertisements.length) {
      if (_currentPage >= widget.advertisements.length) {
        _currentPage = 0;
        if (_pageController.hasClients && widget.advertisements.isNotEmpty) {
          _pageController.jumpToPage(0);
        }
      }
      _restartAutoPlay();
    }
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _restartAutoPlay() {
    _autoPlayTimer?.cancel();
    if (widget.advertisements.length <= 1) return;
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      if (widget.advertisements.length <= 1) return;
      final next = (_currentPage + 1) % widget.advertisements.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final authProvider = context.watch<AuthProvider>();
    final effectiveRole = authProvider.currentUser?.role ?? authProvider.browseRole;
    final height = widget.compact ? 148.0 : 178.0;

    if (widget.isLoading && widget.advertisements.isEmpty) {
      return Padding(
        padding: widget.padding,
        child: Container(
          height: height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(18),
          ),
          child: const Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppColors.primary,
              ),
            ),
          ),
        ),
      );
    }

    if (widget.advertisements.isEmpty) {
      return const SizedBox.shrink();
    }

    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    return Padding(
      padding: widget.padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: height,
            child: Listener(
              onPointerDown: (_) => _autoPlayTimer?.cancel(),
              onPointerUp: (_) => _restartAutoPlay(),
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.advertisements.length,
                onPageChanged: (index) {
                  if (mounted) setState(() => _currentPage = index);
                },
                itemBuilder: (context, index) {
                  final ad = widget.advertisements[index];
                  return _BannerSlideCard(
                    advertisement: ad,
                    effectiveRole: effectiveRole,
                    isBangla: isBangla,
                    compact: widget.compact,
                    currencyFormat: fmt,
                    onTap: () async {
                      await AdvertisementNavigationHelper.openAdvertisement(
                        context,
                        ad,
                      );
                      widget.onAfterNavigate?.call();
                    },
                  );
                },
              ),
            ),
          ),
          if (widget.advertisements.length > 1) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(widget.advertisements.length, (index) {
                final selected = index == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: selected ? 20 : 6,
                  decoration: BoxDecoration(
                    color: widget.onDarkBackground
                        ? (selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.4))
                        : (selected ? AppColors.primary : Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(6),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }
}

class _BannerSlideCard extends StatelessWidget {
  final AdvertisementModel advertisement;
  final UserRole effectiveRole;
  final bool isBangla;
  final bool compact;
  final NumberFormat currencyFormat;
  final VoidCallback onTap;

  const _BannerSlideCard({
    required this.advertisement,
    required this.effectiveRole,
    required this.isBangla,
    required this.compact,
    required this.currencyFormat,
    required this.onTap,
  });

  String _ctaLabel() {
    if (advertisement.type == AdvertisementType.product) {
      if (effectiveRole == UserRole.buyer) {
        return isBangla ? 'পণ্য দেখুন' : 'Shop Now';
      }
      return isBangla ? 'বিস্তারিত' : 'View Product';
    } else {
      if (effectiveRole == UserRole.farmer) {
        return isBangla ? 'অফার দিন' : 'Make Offer';
      }
      return isBangla ? 'চাহিদা দেখুন' : 'View Demand';
    }
  }

  String? _subtitleText() {
    if (advertisement.type == AdvertisementType.product &&
        advertisement.product != null) {
      final p = advertisement.product!;
      return '${currencyFormat.format(p.minimumPrice)}/${p.unit} • ${p.quantity.toStringAsFixed(0)} ${p.unit}';
    }
    if (advertisement.type == AdvertisementType.demand &&
        advertisement.demand != null) {
      final d = advertisement.demand!;
      return '${currencyFormat.format(d.callingPrice)}/kg • ${d.quantity.toStringAsFixed(0)} KG • ${d.deliveryLocation}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isProduct = advertisement.type == AdvertisementType.product;
    final badgeColor = isProduct
        ? const Color(0xFF16A34A)
        : const Color(0xFFEA580C);
    final subtitle = _subtitleText();

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: const Color(0xFF0F172A),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Banner Image
              ProductImageView(
                imageUrl: advertisement.resolvedBannerUrl,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                fallbackIcon: isProduct
                    ? Icons.storefront_rounded
                    : Icons.campaign_rounded,
              ),

              // Gradient Overlay for legibility
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.22),
                      Colors.black.withValues(alpha: 0.12),
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    stops: const [0.0, 0.42, 1.0],
                  ),
                ),
              ),

              // Top Badges
              Positioned(
                top: 10,
                left: 12,
                right: 12,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isProduct
                                ? Icons.local_offer_rounded
                                : Icons.campaign_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isProduct
                                ? (isBangla ? 'বিশেষ পণ্য' : 'FEATURED PRODUCT')
                                : (isBangla ? 'বিশেষ চাহিদা' : 'FEATURED DEMAND'),
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Text(
                        isBangla ? 'বিজ্ঞাপন' : 'AD',
                        style: GoogleFonts.outfit(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Bottom Title, Metadata & Role-Aware CTA
              Positioned(
                left: 14,
                right: 14,
                bottom: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            advertisement.displayTitle,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              color: Colors.white,
                              fontSize: compact ? 15 : 17,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _ctaLabel(),
                            style: GoogleFonts.outfit(
                              color: badgeColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 14,
                            color: badgeColor,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-bleed hero advertisement banner designed to fill a [SliverAppBar]'s
/// `FlexibleSpaceBar.background` edge-to-edge with cinematic scrims,
/// role-aware badges & CTA, auto-play, and indicator capsules.
class SliverAdvertisementBanner extends StatefulWidget {
  final List<AdvertisementModel> advertisements;
  final VoidCallback? onAfterNavigate;

  const SliverAdvertisementBanner({
    super.key,
    required this.advertisements,
    this.onAfterNavigate,
  });

  @override
  State<SliverAdvertisementBanner> createState() =>
      _SliverAdvertisementBannerState();
}

class _SliverAdvertisementBannerState extends State<SliverAdvertisementBanner> {
  late final PageController _pageController;
  Timer? _autoPlayTimer;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _restartAutoPlay();
  }

  @override
  void didUpdateWidget(covariant SliverAdvertisementBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.advertisements.length != widget.advertisements.length) {
      if (_currentPage >= widget.advertisements.length) {
        _currentPage = 0;
        if (_pageController.hasClients && widget.advertisements.isNotEmpty) {
          _pageController.jumpToPage(0);
        }
      }
      _restartAutoPlay();
    }
  }

  @override
  void dispose() {
    _autoPlayTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _restartAutoPlay() {
    _autoPlayTimer?.cancel();
    if (widget.advertisements.length <= 1) return;
    _autoPlayTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_pageController.hasClients) return;
      if (widget.advertisements.length <= 1) return;
      final next = (_currentPage + 1) % widget.advertisements.length;
      _pageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 460),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  String _ctaLabel(
    AdvertisementModel ad,
    UserRole effectiveRole,
    bool isBangla,
  ) {
    if (ad.type == AdvertisementType.product) {
      if (effectiveRole == UserRole.buyer) {
        return isBangla ? 'পণ্য দেখুন' : 'Shop Now';
      }
      return isBangla ? 'বিস্তারিত' : 'View Product';
    }
    if (effectiveRole == UserRole.farmer) {
      return isBangla ? 'অফার দিন' : 'Make Offer';
    }
    return isBangla ? 'চাহিদা দেখুন' : 'View Demand';
  }

  String? _subtitleText(AdvertisementModel ad, NumberFormat fmt) {
    if (ad.type == AdvertisementType.product && ad.product != null) {
      final p = ad.product!;
      return '${fmt.format(p.minimumPrice)}/${p.unit} • ${p.quantity.toStringAsFixed(0)} ${p.unit}';
    }
    if (ad.type == AdvertisementType.demand && ad.demand != null) {
      final d = ad.demand!;
      return '${fmt.format(d.callingPrice)}/kg • ${d.quantity.toStringAsFixed(0)} KG • ${d.deliveryLocation}';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.advertisements.isEmpty) {
      return const SizedBox.shrink();
    }

    final isBangla = context.watch<AppStateProvider>().appLocale == 'bn';
    final authProvider = context.watch<AuthProvider>();
    final effectiveRole =
        authProvider.currentUser?.role ?? authProvider.browseRole;
    final fmt = NumberFormat.currency(symbol: '৳', decimalDigits: 0);
    final hasMultiple = widget.advertisements.length > 1;

    return Listener(
      onPointerDown: (_) => _autoPlayTimer?.cancel(),
      onPointerUp: (_) => _restartAutoPlay(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed swipeable slides
          PageView.builder(
            controller: _pageController,
            itemCount: widget.advertisements.length,
            onPageChanged: (index) {
              if (mounted) setState(() => _currentPage = index);
            },
            itemBuilder: (context, index) {
              final ad = widget.advertisements[index];
              final isProduct = ad.type == AdvertisementType.product;
              final accentColor = isProduct
                  ? const Color(0xFF22C55E)
                  : const Color(0xFFF97316);
              final ctaTextColor = isProduct
                  ? const Color(0xFF15803D)
                  : const Color(0xFFC2410C);
              final subtitle = _subtitleText(ad, fmt);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () async {
                  await AdvertisementNavigationHelper.openAdvertisement(
                    context,
                    ad,
                  );
                  widget.onAfterNavigate?.call();
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Hero Image
                    ColoredBox(
                      color: const Color(0xFF0F2417),
                      child: ProductImageView(
                        imageUrl: ad.resolvedBannerUrl,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        fallbackIcon: isProduct
                            ? Icons.storefront_rounded
                            : Icons.campaign_rounded,
                      ),
                    ),

                    // Top Scrim for pinned AppBar legibility
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.62),
                            Colors.black.withValues(alpha: 0.28),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.24, 0.44],
                        ),
                      ),
                    ),

                    // Bottom Editorial Scrim for headline & CTA legibility
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.35),
                            Colors.black.withValues(alpha: 0.84),
                          ],
                          stops: const [0.42, 0.72, 1.0],
                        ),
                      ),
                    ),

                    // Editorial Bottom Content
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: hasMultiple ? 26 : 16,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Badge Row
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        color: accentColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      isProduct
                                          ? (isBangla
                                                ? 'বিশেষ পণ্য'
                                                : 'FEATURED PRODUCT')
                                          : (isBangla
                                                ? 'বিশেষ চাহিদা'
                                                : 'FEATURED DEMAND'),
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.6,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3.5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  isBangla ? 'বিজ্ঞাপন' : 'SPONSORED',
                                  style: GoogleFonts.outfit(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Title + Subtitle + CTA Pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      ad.displayTitle,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.outfit(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                        height: 1.18,
                                        shadows: const [
                                          Shadow(
                                            color: Color(0x66000000),
                                            blurRadius: 6,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (subtitle != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        subtitle,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.outfit(
                                          color: Colors.white.withValues(
                                            alpha: 0.9,
                                          ),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.22,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _ctaLabel(ad, effectiveRole, isBangla),
                                      style: GoogleFonts.outfit(
                                        color: ctaTextColor,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 14,
                                      color: ctaTextColor,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Bottom Indicator Bar & Slide Counter
          if (hasMultiple)
            Positioned(
              left: 16,
              right: 16,
              bottom: 10,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(widget.advertisements.length, (i) {
                      final selected = i == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(right: 5),
                        height: 4.5,
                        width: selected ? 22 : 6,
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    }),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: Text(
                      '${_currentPage + 1} / ${widget.advertisements.length}',
                      style: GoogleFonts.outfit(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
