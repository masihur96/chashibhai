import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/custom_search_bar.dart';
import '../../../../core/presentation/widgets/demand_card.dart';
import '../../../../core/presentation/widgets/empty_state_widget.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../buyer/presentation/state/demand_provider.dart';
import './demand_details_screen.dart';

class DemandMarketplaceScreen extends StatefulWidget {
  const DemandMarketplaceScreen({super.key});

  @override
  State<DemandMarketplaceScreen> createState() =>
      _DemandMarketplaceScreenState();
}

class _DemandMarketplaceScreenState extends State<DemandMarketplaceScreen> {
  String _searchQuery = '';
  String _selectedCategory = 'All';
  String _selectedTradeType = 'All';

  static const List<String> _categories = [
    'All',
    'Vegetables',
    'Fruits',
    'Grains',
    'Rice',
    'Spices',
  ];

  static const List<String> _tradeTypes = [
    'All',
    'Auction',
    'Negotiation',
  ];

  @override
  Widget build(BuildContext context) {
    final allDemands = context.watch<DemandProvider>().demands;
    final currencyFormat = NumberFormat.currency(symbol: '৳', decimalDigits: 0);

    final filteredDemands = allDemands.where((d) {
      final q = _searchQuery.trim().toLowerCase();
      final matchesQuery =
          q.isEmpty ||
          d.productName.toLowerCase().contains(q) ||
          d.deliveryLocation.toLowerCase().contains(q) ||
          (d.buyerName?.toLowerCase().contains(q) ?? false);
      final matchesCategory =
          _selectedCategory == 'All' ||
          d.productName.toLowerCase().contains(_selectedCategory.toLowerCase());
      final matchesTradeType =
          _selectedTradeType == 'All' ||
          (_selectedTradeType == 'Auction' &&
              (d.tradeType == TradeType.auction ||
                  d.tradeType == TradeType.both)) ||
          (_selectedTradeType == 'Negotiation' &&
              (d.tradeType == TradeType.negotiation ||
                  d.tradeType == TradeType.both));
      return matchesQuery && matchesCategory && matchesTradeType;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F8),
      appBar: AppBar(
        title: Text(
          'Demand Marketplace',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  label: 'Search Demands',
                  child: CustomSearchBar(
                    hintText: 'Search by crop, buyer, or location...',
                    onChanged: (value) => setState(() => _searchQuery = value),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final cat = _categories[index];
                      final selected = _selectedCategory == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                        selectedColor: AppColors.primary,
                        backgroundColor: Colors.grey.shade100,
                        side: BorderSide(
                          color: selected
                              ? AppColors.primary
                              : Colors.grey.shade300,
                        ),
                        labelStyle: GoogleFonts.outfit(
                          fontSize: 12,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: selected
                              ? Colors.white
                              : AppColors.textPrimary,
                        ),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Text(
                      'Type:',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ..._tradeTypes.map((type) {
                      final selected = _selectedTradeType == type;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(type),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedTradeType = type),
                          selectedColor: const Color(
                            0xFFE65100,
                          ).withValues(alpha: 0.14),
                          backgroundColor: Colors.white,
                          side: BorderSide(
                            color: selected
                                ? const Color(0xFFE65100)
                                : Colors.grey.shade300,
                          ),
                          labelStyle: GoogleFonts.outfit(
                            fontSize: 11.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? const Color(0xFFE65100)
                                : AppColors.textSecondary,
                          ),
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredDemands.isEmpty
                ? const EmptyStateWidget(
                    icon: Icons.campaign_outlined,
                    title: 'No Demands Found',
                    subtitle: 'No demands match your current search or filters.',
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
                    itemCount: filteredDemands.length,
                    itemBuilder: (context, index) {
                      final demand = filteredDemands[index];
                      return Semantics(
                        label: 'Demand Card ${index + 1}',
                        child: DemandCard(
                          demand: demand,
                          currencyFormat: currencyFormat,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    DemandDetailsScreen(demand: demand),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
