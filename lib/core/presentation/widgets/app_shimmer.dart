import 'package:flutter/material.dart';

/// Smooth, zero-dependency animated shimmer wrapper used app-wide for
/// layout-matched loading skeletons.
class AppShimmer extends StatefulWidget {
  final Widget child;
  final Color baseColor;
  final Color highlightColor;
  final Duration duration;

  const AppShimmer({
    super.key,
    required this.child,
    this.baseColor = const Color(0xFFE6EBE7),
    this.highlightColor = const Color(0xFFF6F9F6),
    this.duration = const Duration(milliseconds: 1350),
  });

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = (_controller.value * 2.6) - 1.3;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide, -0.25),
              end: Alignment(1.0 + slide, 0.25),
              colors: [
                widget.baseColor,
                widget.highlightColor,
                widget.baseColor,
              ],
              stops: const [0.15, 0.5, 0.85],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Basic rounded rectangle or circular placeholder block used inside shimmers.
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double radius;
  final bool isCircle;
  final Color color;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.radius = 8,
    this.isCircle = false,
    this.color = const Color(0xFFE4E9E5),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(radius),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. PRODUCT GRID SHIMMER (Matches ProductCard & _MarketplaceProductCard)
// ─────────────────────────────────────────────────────────────────────────────

class ProductGridShimmer extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;
  final bool showBidButton;
  final EdgeInsetsGeometry padding;

  const ProductGridShimmer({
    super.key,
    this.itemCount = 4,
    this.shrinkWrap = false,
    this.showBidButton = false,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount =
            !showBidButton && constraints.maxWidth >= 700 ? 3 : 2;
        return AppShimmer(
          child: GridView.builder(
            shrinkWrap: shrinkWrap,
            physics: shrinkWrap
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            padding: padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: showBidButton ? 0.65 : 0.72,
            ),
            itemCount: itemCount,
            itemBuilder: (_, __) => Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE5EAE6)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Expanded(
                    child: ShimmerBox(
                      width: double.infinity,
                      height: double.infinity,
                      radius: 0,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(11),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const ShimmerBox(width: 58, height: 10, radius: 4),
                        const SizedBox(height: 6),
                        const ShimmerBox(width: 115, height: 14, radius: 5),
                        const SizedBox(height: 6),
                        const ShimmerBox(width: 82, height: 11, radius: 4),
                        const SizedBox(height: 8),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ShimmerBox(width: 66, height: 14, radius: 5),
                            ShimmerBox(width: 42, height: 12, radius: 4),
                          ],
                        ),
                        if (showBidButton) ...[
                          const SizedBox(height: 9),
                          const ShimmerBox(
                            width: double.infinity,
                            height: 30,
                            radius: 8,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. DEMAND CARD SHIMMERS (Matches DemandCard compact & full list)
// ─────────────────────────────────────────────────────────────────────────────

class DemandCardShimmer extends StatelessWidget {
  final bool compact;
  final EdgeInsetsGeometry? margin;

  const DemandCardShimmer({
    super.key,
    this.compact = false,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final imageHeight = compact ? 152.0 : 168.0;
    return Container(
      margin: margin ?? const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE5EAE6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ShimmerBox(width: double.infinity, height: imageHeight, radius: 0),
          Padding(
            padding: EdgeInsets.all(compact ? 12 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerBox(width: 150, height: 17, radius: 6),
                    ShimmerBox(width: 56, height: 22, radius: 12),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    ShimmerBox(width: 20, height: 20, isCircle: true),
                    SizedBox(width: 8),
                    ShimmerBox(width: 90, height: 12, radius: 4),
                    SizedBox(width: 12),
                    ShimmerBox(width: 100, height: 12, radius: 4),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF6FAF6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ShimmerBox(width: 68, height: 26, radius: 6),
                      ShimmerBox(width: 68, height: 26, radius: 6),
                      ShimmerBox(width: 54, height: 26, radius: 6),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerBox(width: 82, height: 24, radius: 8),
                    ShimmerBox(width: 94, height: 26, radius: 12),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DemandHorizontalShimmer extends StatelessWidget {
  final int itemCount;
  const DemandHorizontalShimmer({super.key, this.itemCount = 2});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SizedBox(
        height: 396,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: itemCount,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => const SizedBox(
            width: 304,
            child: DemandCardShimmer(
              compact: true,
              margin: EdgeInsets.only(bottom: 6),
            ),
          ),
        ),
      ),
    );
  }
}

class DemandListShimmer extends StatelessWidget {
  final int itemCount;
  final EdgeInsetsGeometry padding;

  const DemandListShimmer({
    super.key,
    this.itemCount = 3,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 90),
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.builder(
        padding: padding,
        itemCount: itemCount,
        itemBuilder: (_, __) => const DemandCardShimmer(),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. BUYING GROUP SHIMMERS (Matches _GroupCard & GroupsListScreen)
// ─────────────────────────────────────────────────────────────────────────────

class GroupCardShimmer extends StatelessWidget {
  final bool isFullWidth;

  const GroupCardShimmer({super.key, this.isFullWidth = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: isFullWidth ? double.infinity : 256,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5EAE6)),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 72, height: 18, radius: 6),
              ShimmerBox(width: 58, height: 16, radius: 5),
            ],
          ),
          SizedBox(height: 10),
          Row(
            children: [
              ShimmerBox(width: 38, height: 38, radius: 10),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 130, height: 14, radius: 5),
                    SizedBox(height: 6),
                    ShimmerBox(width: 100, height: 11, radius: 4),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 12),
          ShimmerBox(width: double.infinity, height: 6, radius: 4),
          SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ShimmerBox(width: 110, height: 11, radius: 4),
              ShimmerBox(width: 32, height: 11, radius: 4),
            ],
          ),
        ],
      ),
    );
  }
}

class GroupHorizontalShimmer extends StatelessWidget {
  final int itemCount;
  const GroupHorizontalShimmer({super.key, this.itemCount = 2});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SizedBox(
        height: 168,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: itemCount,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => const GroupCardShimmer(isFullWidth: false),
        ),
      ),
    );
  }
}

class GroupListShimmer extends StatelessWidget {
  final int itemCount;
  const GroupListShimmer({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => const GroupCardShimmer(isFullWidth: true),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. ORDER LIST SHIMMER (Matches OrdersScreen order cards)
// ─────────────────────────────────────────────────────────────────────────────

class OrderListShimmer extends StatelessWidget {
  final int itemCount;
  const OrderListShimmer({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 92, height: 14, radius: 5),
                  ShimmerBox(width: 76, height: 22, radius: 12),
                ],
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  ShimmerBox(width: 56, height: 56, radius: 12),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 140, height: 15, radius: 5),
                        SizedBox(height: 6),
                        ShimmerBox(width: 100, height: 12, radius: 4),
                        SizedBox(height: 6),
                        ShimmerBox(width: 80, height: 14, radius: 5),
                      ],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12),
              Divider(height: 1),
              SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 110, height: 12, radius: 4),
                  ShimmerBox(width: 82, height: 28, radius: 8),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. BID, NEGOTIATION & OFFERS SHIMMERS
// ─────────────────────────────────────────────────────────────────────────────

class BidListShimmer extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;

  const BidListShimmer({
    super.key,
    this.itemCount = 3,
    this.shrinkWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ShimmerBox(width: 52, height: 52, radius: 12),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 130, height: 15, radius: 5),
                        SizedBox(height: 6),
                        ShimmerBox(width: 90, height: 12, radius: 4),
                      ],
                    ),
                  ),
                  ShimmerBox(width: 68, height: 22, radius: 12),
                ],
              ),
              SizedBox(height: 12),
              ShimmerBox(width: double.infinity, height: 38, radius: 10),
              SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 72, height: 12, radius: 4),
                  Row(
                    children: [
                      ShimmerBox(width: 86, height: 30, radius: 8),
                      SizedBox(width: 8),
                      ShimmerBox(width: 70, height: 30, radius: 8),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NegotiationListShimmer extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;

  const NegotiationListShimmer({
    super.key,
    this.itemCount = 3,
    this.shrinkWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ShimmerBox(width: 40, height: 40, isCircle: true),
                  SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ShimmerBox(width: 135, height: 14, radius: 5),
                        SizedBox(height: 5),
                        ShimmerBox(width: 96, height: 12, radius: 4),
                      ],
                    ),
                  ),
                  ShimmerBox(width: 72, height: 22, radius: 12),
                ],
              ),
              SizedBox(height: 10),
              ShimmerBox(width: double.infinity, height: 36, radius: 10),
              SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: ShimmerBox(height: 34, radius: 9)),
                  SizedBox(width: 8),
                  Expanded(child: ShimmerBox(height: 34, radius: 9)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DemandOffersShimmer extends StatelessWidget {
  const DemandOffersShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header demand card skeleton
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE5EAE6)),
            ),
            child: const Column(
              children: [
                Row(
                  children: [
                    ShimmerBox(width: 86, height: 86, radius: 14),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ShimmerBox(width: 110, height: 18, radius: 10),
                          SizedBox(height: 8),
                          ShimmerBox(width: 160, height: 16, radius: 6),
                          SizedBox(height: 8),
                          ShimmerBox(width: 120, height: 12, radius: 4),
                        ],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 14),
                Divider(height: 1),
                SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ShimmerBox(width: 74, height: 32, radius: 6),
                    ShimmerBox(width: 74, height: 32, radius: 6),
                    ShimmerBox(width: 74, height: 32, radius: 6),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // Intelligence banner skeleton
          const ShimmerBox(width: double.infinity, height: 84, radius: 16),
          const SizedBox(height: 16),
          // Offer cards skeleton
          for (int i = 0; i < 3; i++) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAE6)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      ShimmerBox(width: 44, height: 44, isCircle: true),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ShimmerBox(width: 130, height: 15, radius: 5),
                            SizedBox(height: 6),
                            ShimmerBox(width: 90, height: 12, radius: 4),
                          ],
                        ),
                      ),
                      ShimmerBox(width: 54, height: 12, radius: 4),
                    ],
                  ),
                  SizedBox(height: 12),
                  ShimmerBox(width: double.infinity, height: 52, radius: 12),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      ShimmerBox(width: 82, height: 38, radius: 10),
                      SizedBox(width: 10),
                      Expanded(child: ShimmerBox(height: 38, radius: 10)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 6. DIRECTORY, WALLET, TRANSACTIONS, ESCROW & NOTIFICATIONS SHIMMERS
// ─────────────────────────────────────────────────────────────────────────────

class DirectoryListShimmer extends StatelessWidget {
  final int itemCount;
  const DirectoryListShimmer({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Row(
            children: [
              ShimmerBox(width: 52, height: 52, isCircle: true),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 140, height: 15, radius: 5),
                    SizedBox(height: 7),
                    ShimmerBox(width: 110, height: 12, radius: 4),
                  ],
                ),
              ),
              ShimmerBox(width: 34, height: 34, isCircle: true),
            ],
          ),
        ),
      ),
    );
  }
}

class TransactionListShimmer extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;
  final EdgeInsetsGeometry padding;

  const TransactionListShimmer({
    super.key,
    this.itemCount = 4,
    this.shrinkWrap = true,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Row(
            children: [
              ShimmerBox(width: 42, height: 42, radius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 130, height: 14, radius: 5),
                    SizedBox(height: 6),
                    ShimmerBox(width: 90, height: 11, radius: 4),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ShimmerBox(width: 68, height: 14, radius: 5),
                  SizedBox(height: 6),
                  ShimmerBox(width: 48, height: 11, radius: 4),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EscrowListShimmer extends StatelessWidget {
  final int itemCount;
  final bool shrinkWrap;
  final EdgeInsetsGeometry padding;

  const EscrowListShimmer({
    super.key,
    this.itemCount = 3,
    this.shrinkWrap = true,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        shrinkWrap: shrinkWrap,
        physics: shrinkWrap
            ? const NeverScrollableScrollPhysics()
            : const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 110, height: 14, radius: 5),
                  ShimmerBox(width: 78, height: 22, radius: 12),
                ],
              ),
              SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 96, height: 20, radius: 6),
                  ShimmerBox(width: 84, height: 12, radius: 4),
                ],
              ),
              SizedBox(height: 10),
              ShimmerBox(width: 180, height: 12, radius: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class NotificationListShimmer extends StatelessWidget {
  final int itemCount;
  const NotificationListShimmer({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5EAE6)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 40, height: 40, isCircle: true),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 165, height: 14, radius: 5),
                    SizedBox(height: 6),
                    ShimmerBox(width: double.infinity, height: 11, radius: 4),
                    SizedBox(height: 5),
                    ShimmerBox(width: 80, height: 10, radius: 4),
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

// ─────────────────────────────────────────────────────────────────────────────
// 7. FULL DETAIL PAGE SHIMMER (Matches ProductDetailScreen & GroupDetailScreen)
// ─────────────────────────────────────────────────────────────────────────────

class DetailPageShimmer extends StatelessWidget {
  const DetailPageShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return AppShimmer(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBox(width: double.infinity, height: 270, radius: 0),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      ShimmerBox(width: 190, height: 24, radius: 7),
                      ShimmerBox(width: 74, height: 26, radius: 14),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const ShimmerBox(width: 160, height: 14, radius: 5),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5EAE6)),
                    ),
                    child: const Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ShimmerBox(width: 110, height: 34, radius: 6),
                            ShimmerBox(width: 100, height: 34, radius: 6),
                          ],
                        ),
                        SizedBox(height: 14),
                        Divider(height: 1),
                        SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            ShimmerBox(width: 78, height: 16, radius: 5),
                            ShimmerBox(width: 78, height: 16, radius: 5),
                            ShimmerBox(width: 78, height: 16, radius: 5),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const ShimmerBox(width: 140, height: 16, radius: 5),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5EAE6)),
                    ),
                    child: const Row(
                      children: [
                        ShimmerBox(width: 48, height: 48, isCircle: true),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShimmerBox(width: 130, height: 14, radius: 5),
                              SizedBox(height: 6),
                              ShimmerBox(width: 95, height: 12, radius: 4),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  const ShimmerBox(
                    width: double.infinity,
                    height: 130,
                    radius: 16,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
