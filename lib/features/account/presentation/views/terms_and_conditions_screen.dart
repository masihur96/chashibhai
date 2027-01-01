import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';

class TermsAndConditionsScreen extends StatefulWidget {
  const TermsAndConditionsScreen({super.key});

  @override
  State<TermsAndConditionsScreen> createState() =>
      _TermsAndConditionsScreenState();
}

class _TermsAndConditionsScreenState extends State<TermsAndConditionsScreen> {
  final ScrollController _scrollController = ScrollController();
  late final List<GlobalKey> _sectionKeys;

  static const List<_TermsSection> _sections = [
    _TermsSection(
      icon: Icons.verified_user_outlined,
      color: Color(0xFF2E7D32),
      chipLabel: 'Eligibility & KYC',
      title: '1. Account Eligibility & KYC Verification',
      summary:
          'Participation in ChashiBhai (চাষী মঞ্চ) B2B agricultural trading requires accurate registration and identity verification.',
      clauses: [
        'Users must register under an accurate role (Farmer/Seller or Buyer) and maintain truthful contact, district, and delivery details.',
        'National ID (NID) and KYC verification may be required before listing high-value produce, placing bids, or withdrawing wallet funds.',
        'Each account is personal or tied to a verified agribusiness entity; sharing credentials or operating duplicate accounts to manipulate trades is prohibited.',
      ],
    ),
    _TermsSection(
      icon: Icons.inventory_2_outlined,
      color: Color(0xFF1565C0),
      chipLabel: 'Listings & Grade',
      title: '2. Product Listings, Quality Grading & Pricing',
      summary:
          'Farmers must represent produce quantity, pricing, schedule, and grade specifications truthfully.',
      clauses: [
        'Every product listing must state accurate product name, category, available quantity, unit (e.g., KG, Tons, Monds, Bag), minimum/asking price, and listing start/end times.',
        'When a Grade (e.g., Grade A, B, C) and Grade Description (such as grain uniformity, moisture percentage, or harvest condition) are provided, the delivered produce must match those declared specifications.',
        'Uploaded product photos must reflect the actual batch being offered. Misleading stock or edited images may result in listing removal.',
      ],
    ),
    _TermsSection(
      icon: Icons.gavel_rounded,
      color: Color(0xFFE65100),
      chipLabel: 'Auctions',
      title: '3. Auctions & Competitive Bidding',
      summary:
          'Bids placed on auction-enabled listings represent binding purchase commitments.',
      clauses: [
        'Buyers may place bids equal to or above the farmer’s minimum starting price (and above the current highest bid) while the auction window is active.',
        'Once submitted, a bid cannot be arbitrarily retracted. Buyers must ensure sufficient wallet funds to honor winning bids.',
        'Farmers may accept the highest eligible bid or allow the auction to conclude at the scheduled end time. Shill bidding or artificial price inflation is strictly prohibited.',
      ],
    ),
    _TermsSection(
      icon: Icons.handshake_outlined,
      color: Color(0xFF00838F),
      chipLabel: 'Negotiations',
      title: '4. Direct Negotiations & Counter-Offers',
      summary:
          'Private price negotiations allow Farmers and Buyers to agree on custom trade terms.',
      clauses: [
        'For listings or demands supporting Negotiation (or Both), either party may submit offers and counter-offers specifying price per unit and quantity.',
        'An agreement becomes binding only when one party formally accepts the active offer, triggering order creation and escrow lock.',
        'Unaccepted offers expire automatically if the listing ends or if either party declines or cancels prior to acceptance.',
      ],
    ),
    _TermsSection(
      icon: Icons.campaign_outlined,
      color: Color(0xFF6A1B9A),
      chipLabel: 'Demands',
      title: '5. Buyer Demands & Farmer Offers',
      summary:
          'Buyers can broadcast procurement demands with target prices, grades, and delivery locations.',
      clauses: [
        'Demand posts must specify product name, required quantity, target calling price, delivery location, expiry time, and any required Grade or Grade Description.',
        'Farmers submitting offers against a demand commit to supplying the quoted quantity and grade at the offered price within the buyer’s timeline.',
        'Buyers should maintain sufficient wallet balance to cover the escrow amount before accepting a farmer’s offer.',
      ],
    ),
    _TermsSection(
      icon: Icons.groups_outlined,
      color: Color(0xFF283593),
      chipLabel: 'Group Buying',
      title: '6. Group Buying & Collective Orders',
      summary:
          'Multiple buyers may pool demand volume to unlock bulk pricing from farmers.',
      clauses: [
        'Group organizers define target quantity, product specifications, deadline, and delivery coordination terms when opening a Buying Group.',
        'Participants joining a Buying Group commit to their pledged share of the total order once the group target is reached and confirmed.',
        'Group-converted demands follow the same escrow, grading, and delivery verification rules as individual B2B trades.',
      ],
    ),
    _TermsSection(
      icon: Icons.account_balance_wallet_outlined,
      color: Color(0xFF2E7D32),
      chipLabel: 'Wallet & Escrow',
      title: '7. Wallet, Escrow Protection & Settlements',
      summary:
          'All marketplace payments are protected through ChashiBhai’s escrow workflow.',
      clauses: [
        'Upon order confirmation (via accepted bid, negotiation, or demand offer), the full order value is locked in escrow from the buyer’s wallet.',
        'Escrowed funds remain protected until the buyer confirms satisfactory delivery or an administrative dispute resolution is finalized.',
        'Completed settlements are credited to the farmer’s wallet, subject to any applicable platform service or transaction fees disclosed at checkout.',
      ],
    ),
    _TermsSection(
      icon: Icons.local_shipping_outlined,
      color: Color(0xFF00695C),
      chipLabel: 'Delivery & Orders',
      title: '8. Order Fulfillment, Delivery & Inspection',
      summary:
          'Timely dispatch and transparent quality inspection protect both Farmers and Buyers.',
      clauses: [
        'Farmers must dispatch orders within the agreed timeframe and update order status accurately through delivery.',
        'Buyers must inspect the delivered produce promptly upon arrival against the agreed quantity, unit, grade, and grade description.',
        'Confirming receipt releases escrowed funds to the farmer. Unjustified delays in confirming verified deliveries may be reviewed by support.',
      ],
    ),
    _TermsSection(
      icon: Icons.balance_outlined,
      color: Color(0xFFC62828),
      chipLabel: 'Disputes & Refunds',
      title: '9. Cancellations, Disputes & Refunds',
      summary:
          'Fair resolution mechanisms apply when quality, quantity, or delivery issues arise.',
      clauses: [
        'If delivered goods materially deviate from the declared grade, grade description, or quantity, the buyer may raise a dispute before releasing escrow.',
        'Both parties must submit supporting evidence (photos, weighbridge slips, chat/offer records) for administrative review.',
        'ChashiBhai’s resolution team may issue a full refund, partial adjustment, or escrow release based on verified trade records.',
      ],
    ),
    _TermsSection(
      icon: Icons.policy_outlined,
      color: Color(0xFF455A64),
      chipLabel: 'Compliance',
      title: '10. Prohibited Conduct & Platform Enforcement',
      summary:
          'Users must trade ethically and respect platform rules and applicable laws.',
      clauses: [
        'Off-platform circumvention of escrow, fake listings, non-delivery fraud, abusive communication, or spam advertisements are strictly forbidden.',
        'ChashiBhai reserves the right to suspend accounts, freeze disputed balances, or cancel non-compliant listings to protect marketplace integrity.',
        'Continued use of the platform constitutes acceptance of these Trading Terms & Conditions and any future updates published in-app.',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _sectionKeys = List.generate(_sections.length, (_) => GlobalKey());
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToSection(int index) {
    final ctx = _sectionKeys[index].currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          'Trading Terms & Conditions',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Quick-jump section bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _sections.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final section = _sections[index];
                  return ActionChip(
                    avatar: Icon(
                      section.icon,
                      size: 16,
                      color: section.color,
                    ),
                    label: Text(
                      section.chipLabel,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    backgroundColor: Colors.grey.shade100,
                    side: BorderSide(color: Colors.grey.shade300),
                    onPressed: () => _scrollToSection(index),
                  );
                },
              ),
            ),
          ),
          Divider(height: 1, color: Colors.grey.shade200),

          // Main scrollable terms content
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _buildHeaderBanner(),
                const SizedBox(height: 16),
                for (int i = 0; i < _sections.length; i++) ...[
                  _buildSectionCard(_sections[i], _sectionKeys[i]),
                  const SizedBox(height: 12),
                ],
                _buildFooterCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.gavel_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ChashiBhai Marketplace Agreement',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Effective: January 2027 • Applies to all trades',
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'These Trading Terms & Conditions govern all Farmers, Buyers, and Buying Groups using product listings, auctions, direct negotiations, buyer demands, wallet escrow, and order fulfillment on ChashiBhai (চাষী মঞ্চ).',
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: Colors.white.withValues(alpha: 0.92),
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard(_TermsSection section, Key key) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: section.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(section.icon, color: section.color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  section.title,
                  style: GoogleFonts.outfit(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            section.summary,
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          ...section.clauses.map(
            (clause) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: section.color,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      clause,
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooterCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF6F9F6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Questions about a trade, escrow lock, or dispute? Contact ChashiBhai Support from Help & Support in the sidebar.',
              style: GoogleFonts.outfit(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TermsSection {
  final IconData icon;
  final Color color;
  final String chipLabel;
  final String title;
  final String summary;
  final List<String> clauses;

  const _TermsSection({
    required this.icon,
    required this.color,
    required this.chipLabel,
    required this.title,
    required this.summary,
    required this.clauses,
  });
}
