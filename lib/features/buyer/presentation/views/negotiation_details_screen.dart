import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../core/models/models.dart';
import '../../../../core/presentation/widgets/product_image_view.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../services/notification_service.dart';
import '../../../auth/presentation/state/auth_provider.dart';
import '../../../wallet/presentation/state/order_provider.dart';
import '../../../wallet/presentation/views/wallet_screen.dart';
import '../../data/datasources/buyer_remote_data_source.dart';
import '../state/negotiation_provider.dart';

class NegotiationDetailsScreen extends StatefulWidget {
  final String negotiationId;
  final Negotiation? initialNegotiation;

  const NegotiationDetailsScreen({
    super.key,
    required this.negotiationId,
    this.initialNegotiation,
  });

  @override
  State<NegotiationDetailsScreen> createState() =>
      _NegotiationDetailsScreenState();
}

class _NegotiationDetailsScreenState extends State<NegotiationDetailsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDetails();
    });
  }

  Future<String?> _resolveToken() async {
    String? token;
    try {
      token = context.read<AuthProvider>().token;
    } catch (_) {}
    if (token == null || token.isEmpty) {
      try {
        token = await StorageService().getAccessToken();
      } catch (_) {}
    }
    if (token == null || token.isEmpty) {
      return BuyerRemoteDataSourceImpl.defaultProductNegotiationsToken;
    }
    return token;
  }

  Future<void> _loadDetails() async {
    if (!mounted) return;
    final token = await _resolveToken();
    if (!mounted) return;
    await context.read<NegotiationProvider>().fetchNegotiationById(
          negotiationId: widget.negotiationId,
          token: token,
        );
  }

  Negotiation? _resolveDisplayedNegotiation(NegotiationProvider provider) {
    final selected = provider.selectedNegotiation;
    if (selected != null && selected.id == widget.negotiationId) {
      return selected;
    }
    for (final item in provider.negotiations) {
      if (item.id == widget.negotiationId) return item;
    }
    return widget.initialNegotiation;
  }

  String _formatAmount(double? amount) {
    if (amount == null) return '৳-';
    return amount % 1 == 0
        ? '৳${amount.toStringAsFixed(0)}'
        : '৳${amount.toStringAsFixed(2)}';
  }

  Future<void> _handleAccept(Negotiation neg) async {
    final authProvider = context.read<AuthProvider>();
    OrderProvider? orderProvider;
    try {
      orderProvider = context.read<OrderProvider>();
    } catch (_) {}

    final unitPrice = neg.counterPrice ?? neg.offerPrice ?? 0.0;
    final qty = neg.quantity ?? neg.latestOffer?.quantity ?? 1.0;
    final totalAmount = unitPrice * (qty > 0 ? qty : 1.0);
    final currentUserId = authProvider.currentUser?.id;
    final isFarmer = (currentUserId != null &&
            currentUserId.isNotEmpty &&
            neg.farmerId.isNotEmpty)
        ? currentUserId == neg.farmerId
        : authProvider.userRole == UserRole.farmer;
    final recipientUserId = isFarmer ? neg.buyerId : neg.farmerId;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Confirm Final Acceptance',
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          isFarmer
              ? 'Accept the agreed offer of ${_formatAmount(unitPrice)} (Est. Total: ${_formatAmount(totalAmount)})? The buyer\'s funds will be locked in Escrow.'
              : 'Accept the final agreed offer of ${_formatAmount(unitPrice)} (Total: ${_formatAmount(totalAmount)})? Your wallet balance will be locked in Escrow upon confirmation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dlgCtx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirm & Accept'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      final token = await _resolveToken();
      if (!mounted) return;
      await context.read<NegotiationProvider>().acceptNegotiationDeal(
            negotiationId: neg.id,
            senderId: currentUserId,
            recipientUserId:
                recipientUserId.isNotEmpty ? recipientUserId : null,
            actedByFarmer: isFarmer,
            buyerId: neg.buyerId,
            farmerId: neg.farmerId,
            productName: neg.productName,
            requiredAmount: totalAmount,
            token: token,
          );

      // Refresh authoritative wallet balance & orders from backend
      if (orderProvider != null) {
        orderProvider
            .fetchWalletBalance(token: token, authProvider: authProvider)
            .ignore();
        orderProvider.fetchMyOrders(token: token).ignore();
      }

      if (!mounted) return;
      showDialog<void>(
        context: context,
        builder: (dlgCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Color(0xFF2E7D32)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Order Confirmed',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            isFarmer
                ? 'Negotiation accepted! Order has been confirmed and secured in Escrow.'
                : 'Negotiation accepted! The agreed amount (${_formatAmount(totalAmount)}) is now locked in Escrow for your order.',
          ),
          actions: [
            ElevatedButton(
              onPressed: () => Navigator.pop(dlgCtx),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2E7D32),
                foregroundColor: Colors.white,
              ),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final err = e.toString().replaceFirst('Exception: ', '');
      final isInsufficient = NotificationService.isInsufficientBalanceError(err);
      if (isInsufficient && !isFarmer) {
        _showInsufficientBalanceDialog(requiredAmount: totalAmount);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isInsufficient && isFarmer && neg.buyerId.isNotEmpty
                  ? 'Buyer has insufficient wallet balance. Notification sent to buyer.'
                  : err,
            ),
            backgroundColor: (isInsufficient && isFarmer)
                ? Colors.orange.shade800
                : Colors.red.shade700,
          ),
        );
      }
    }
  }

  void _showInsufficientBalanceDialog({required double requiredAmount}) {
    showDialog<void>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.account_balance_wallet_outlined,
                color: Colors.orange.shade800),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Insufficient Balance',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Insufficient wallet balance. Please add funds to confirm this order.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(dlgCtx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => WalletScreen(requiredAmount: requiredAmount),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF2E7D32),
              foregroundColor: Colors.white,
            ),
            child: const Text('Go to Wallet Deposit'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleReject(Negotiation neg) async {
    try {
      final authProvider = context.read<AuthProvider>();
      final currentUserId = authProvider.currentUser?.id;
      final isFarmer = (currentUserId != null &&
              currentUserId.isNotEmpty &&
              neg.farmerId.isNotEmpty)
          ? currentUserId == neg.farmerId
          : authProvider.userRole == UserRole.farmer;
      final recipientUserId = isFarmer ? neg.buyerId : neg.farmerId;
      final token = await _resolveToken();
      if (!mounted) return;
      await context.read<NegotiationProvider>().rejectNegotiationDeal(
            negotiationId: neg.id,
            senderId: currentUserId,
            recipientUserId:
                recipientUserId.isNotEmpty ? recipientUserId : null,
            actedByFarmer: isFarmer,
            token: token,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Negotiation rejected.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _showCounterOfferSheet(Negotiation neg) async {
    final initialVal = neg.counterPrice ?? neg.offerPrice;
    final amountController = TextEditingController(
      text: initialVal != null
          ? (initialVal % 1 == 0
              ? initialVal.toStringAsFixed(0)
              : initialVal.toStringAsFixed(2))
          : '',
    );
    final initialQty = neg.quantity ?? neg.latestOffer?.quantity;
    final quantityController = TextEditingController(
      text: (initialQty != null && initialQty > 0)
          ? (initialQty % 1 == 0
              ? initialQty.toStringAsFixed(0)
              : initialQty.toStringAsFixed(2))
          : '',
    );
    final noteController = TextEditingController();
    bool submitting = false;
    String? localError;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            top: 24,
            left: 20,
            right: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Submit Counter Offer',
                    style: GoogleFonts.outfit(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed:
                        submitting ? null : () => Navigator.pop(sheetCtx),
                  ),
                ],
              ),
              if (localError != null) ...[
                const SizedBox(height: 8),
                Text(
                  localError!,
                  style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: amountController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  prefixText: '৳ ',
                  labelText: 'Offer Amount',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: quantityController,
                enabled: !submitting,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Quantity (Optional)',
                  hintText: 'e.g., 10',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                enabled: !submitting,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Note (Optional)',
                  hintText: 'e.g., Best price I can do is 44.50 BDT.',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final parsed = double.tryParse(
                            amountController.text.trim(),
                          );
                          if (parsed == null || parsed <= 0) {
                            setSheetState(
                              () => localError =
                                  'Please enter a valid offer amount.',
                            );
                            return;
                          }
                          final qtyText = quantityController.text.trim();
                          double? parsedQty;
                          if (qtyText.isNotEmpty) {
                            parsedQty = double.tryParse(qtyText);
                            if (parsedQty == null || parsedQty <= 0) {
                              setSheetState(
                                () => localError =
                                    'Please enter a valid quantity.',
                              );
                              return;
                            }
                          }
                          setSheetState(() {
                            submitting = true;
                            localError = null;
                          });
                          try {
                            final authProvider = context.read<AuthProvider>();
                            final currentUserId = authProvider.currentUser?.id;
                            final isFarmer = (currentUserId != null &&
                                    currentUserId.isNotEmpty &&
                                    neg.farmerId.isNotEmpty)
                                ? currentUserId == neg.farmerId
                                : authProvider.userRole == UserRole.farmer;
                            final recipientUserId =
                                isFarmer ? neg.buyerId : neg.farmerId;
                            final token = await _resolveToken();
                            if (!mounted) return;
                            await context
                                .read<NegotiationProvider>()
                                .submitOffer(
                                  negotiationId: neg.id,
                                  amount: parsed,
                                  quantity: parsedQty,
                                  note: noteController.text.trim(),
                                  senderId: currentUserId,
                                  recipientUserId: recipientUserId.isNotEmpty
                                      ? recipientUserId
                                      : null,
                                  token: token,
                                );
                            await _loadDetails();
                            if (!sheetCtx.mounted) return;
                            Navigator.pop(sheetCtx);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Counter offer of ${_formatAmount(parsed)} submitted!',
                                ),
                                backgroundColor: const Color(0xFF2E7D32),
                              ),
                            );
                          } catch (e) {
                            if (!sheetCtx.mounted) return;
                            setSheetState(() {
                              submitting = false;
                              localError = e
                                  .toString()
                                  .replaceFirst('Exception: ', '');
                            });
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E7D32),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'Submit Offer',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NegotiationProvider>();
    final currentUser = context.watch<AuthProvider>().currentUser;
    final negotiation = _resolveDisplayedNegotiation(provider);
    final isLoading = provider.isDetailLoading;
    final error = provider.detailError;
    final isSubmitting = provider.isActionSubmitting;
    final isFarmerParticipant = currentUser != null &&
        ((negotiation?.farmerId.isNotEmpty == true &&
                currentUser.id == negotiation!.farmerId) ||
            (negotiation?.farmerId.isEmpty == true &&
                currentUser.role == UserRole.farmer));
    final isBuyerCounterAccept = currentUser != null &&
        negotiation != null &&
        negotiation.status == NegotiationStatus.countered &&
        (currentUser.id == negotiation.buyerId ||
            currentUser.role == UserRole.buyer);
    final canAccept = negotiation != null &&
        currentUser != null &&
        (isFarmerParticipant || isBuyerCounterAccept);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Negotiation Details',
          style: GoogleFonts.outfit(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF2E7D32),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh, color: Colors.white),
            onPressed: isLoading ? null : _loadDetails,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDetails,
        color: const Color(0xFF2E7D32),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildEndpointPill(),
            const SizedBox(height: 14),
            if (error != null && negotiation == null)
              _buildErrorCard(error)
            else if (isLoading && negotiation == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF2E7D32)),
                ),
              )
            else if (negotiation != null) ...[
              if (error != null) ...[
                _buildErrorCard(error),
                const SizedBox(height: 12),
              ],
              _buildOverviewCard(negotiation),
              const SizedBox(height: 16),
              _buildOfferHistorySection(negotiation),
              const SizedBox(height: 90),
            ],
          ],
        ),
      ),
      bottomNavigationBar: negotiation != null &&
              (negotiation.status == NegotiationStatus.pending ||
                  negotiation.status == NegotiationStatus.countered)
          ? SafeArea(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, -4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed:
                            isSubmitting ? null : () => _handleReject(negotiation),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          side: BorderSide(color: Colors.red.shade300),
                          minimumSize: const Size(0, 46),
                        ),
                        child: const Text('Reject'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: isSubmitting
                            ? null
                            : () => _showCounterOfferSheet(negotiation),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.blue.shade700,
                          side: BorderSide(color: Colors.blue.shade300),
                          minimumSize: const Size(0, 46),
                        ),
                        child: const Text('Counter'),
                      ),
                    ),
                    if (canAccept) ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: isSubmitting
                              ? null
                              : () => _handleAccept(negotiation),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2E7D32),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 46),
                          ),
                          child: isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Accept'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildEndpointPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF2E7D32),
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'GET',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '/api/v1/negotiations/${widget.negotiationId}',
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewCard(Negotiation neg) {
    final statusColor = _statusColor(neg.status);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ProductImageView(
                  imageUrl: neg.productImageUrl ?? '',
                  width: 56,
                  height: 56,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      neg.productName ?? 'Negotiation #${neg.id}',
                      style: GoogleFonts.outfit(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (neg.farmerName != null && neg.farmerName!.isNotEmpty)
                      Text(
                        'Farmer: ${neg.farmerName}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    if (neg.buyerName != null && neg.buyerName!.isNotEmpty)
                      Text(
                        'Buyer: ${neg.buyerName}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Colors.grey.shade700,
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  neg.status.name.toUpperCase(),
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _priceColumn(
                  'INITIAL / OFFER',
                  _formatAmount(neg.offerPrice ?? neg.initialAmount),
                  const Color(0xFF2E7D32),
                ),
                if (neg.quantity != null && neg.quantity! > 0)
                  _priceColumn(
                    'QUANTITY',
                    neg.quantity! % 1 == 0
                        ? neg.quantity!.toStringAsFixed(0)
                        : neg.quantity!.toStringAsFixed(2),
                    Colors.black87,
                  ),
                if (neg.counterPrice != null)
                  _priceColumn(
                    'COUNTER OFFER',
                    _formatAmount(neg.counterPrice),
                    Colors.blue.shade800,
                    alignEnd: true,
                  ),
              ],
            ),
          ),
          if (neg.message != null && neg.message!.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              neg.message!,
              style: TextStyle(
                color: Colors.grey.shade800,
                fontSize: 13.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _priceColumn(
    String label,
    String value,
    Color color, {
    bool alignEnd = false,
  }) {
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.bold,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  Widget _buildOfferHistorySection(Negotiation neg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Offer History',
          style: GoogleFonts.outfit(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        if (neg.offers.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Text(
              'No counter offers recorded yet.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          )
        else
          ...neg.offers.map((offer) {
            final isFarmer = (neg.farmerId.isNotEmpty &&
                    offer.senderId == neg.farmerId) ||
                offer.senderRole?.toLowerCase() == 'farmer';
            final isBuyer = (neg.buyerId.isNotEmpty &&
                    offer.senderId == neg.buyerId) ||
                offer.senderRole?.toLowerCase() == 'buyer';
            final resolvedName = offer.senderName?.isNotEmpty == true
                ? offer.senderName!
                : (isFarmer
                    ? (neg.farmerName?.isNotEmpty == true
                        ? neg.farmerName!
                        : 'Farmer')
                    : (isBuyer
                        ? (neg.buyerName?.isNotEmpty == true
                            ? neg.buyerName!
                            : 'Buyer')
                        : (offer.senderRole?.isNotEmpty == true
                            ? offer.senderRole!
                            : 'Participant')));
            final resolvedAvatar = offer.senderAvatar?.isNotEmpty == true
                ? offer.senderAvatar
                : (isFarmer
                    ? neg.farmerAvatarUrl
                    : (isBuyer ? neg.buyerAvatarUrl : null));
            final roleLabel = isFarmer
                ? 'Farmer'
                : (isBuyer
                    ? 'Buyer'
                    : (offer.senderRole?.isNotEmpty == true
                        ? offer.senderRole!
                        : null));
            final roleColor =
                isFarmer ? const Color(0xFF2E7D32) : const Color(0xFF1565C0);
            final initial = resolvedName.trim().isNotEmpty
                ? resolvedName.trim()[0].toUpperCase()
                : '?';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (resolvedAvatar != null && resolvedAvatar.isNotEmpty)
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: roleColor.withValues(alpha: 0.3),
                          width: 1.5,
                        ),
                      ),
                      child: ClipOval(
                        child: ProductImageView(
                          imageUrl: resolvedAvatar,
                          width: 38,
                          height: 38,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.person_outline_rounded,
                        ),
                      ),
                    )
                  else
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: roleColor.withValues(alpha: 0.14),
                      child: Text(
                        initial,
                        style: GoogleFonts.outfit(
                          fontWeight: FontWeight.bold,
                          color: roleColor,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                resolvedName,
                                style: GoogleFonts.outfit(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2E7D32)
                                    .withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFF2E7D32)
                                      .withValues(alpha: 0.2),
                                ),
                              ),
                              child: Text(
                                offer.quantity != null && offer.quantity! > 0
                                    ? '${_formatAmount(offer.amount)} × ${offer.quantity! % 1 == 0 ? offer.quantity!.toStringAsFixed(0) : offer.quantity!.toStringAsFixed(2)}'
                                    : _formatAmount(offer.amount),
                                style: GoogleFonts.outfit(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF2E7D32),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (roleLabel != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: roleColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  roleLabel,
                                  style: GoogleFonts.outfit(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: roleColor,
                                  ),
                                ),
                              ),
                            Text(
                              DateFormat('dd MMM yyyy, hh:mm a')
                                  .format(offer.createdAt.toLocal()),
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                        if (offer.note != null && offer.note!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            offer.note!,
                            style: TextStyle(
                              color: Colors.grey.shade800,
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              error,
              style: TextStyle(color: Colors.red.shade900, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(NegotiationStatus status) {
    switch (status) {
      case NegotiationStatus.pending:
        return const Color(0xFFFFA000);
      case NegotiationStatus.countered:
        return const Color(0xFF1976D2);
      case NegotiationStatus.accepted:
        return const Color(0xFF2E7D32);
      case NegotiationStatus.rejected:
        return const Color(0xFFD32F2F);
    }
  }
}
