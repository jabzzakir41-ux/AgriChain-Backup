// ─────────────────────────────────────────────────────────────
//  payment_screen.dart — Student 4
//  Shows the escrow payment status for a produce batch.
//  Displays whether funds are deposited, released, or refunded.
//  Buyers can request a refund from this screen if the batch
//  was disputed.
// ─────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/status_badge.dart';

class PaymentScreen extends StatefulWidget {
  final String batchId;

  const PaymentScreen({super.key, required this.batchId});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  // ── State ─────────────────────────────────────────────────
  bool _isLoading = false;
  bool _isRefunding = false;
  String _message = '';
  bool _isError = false;
  Map<String, dynamic>? _escrowData;

  @override
  void initState() {
    super.initState();
    _loadEscrowData();
  }

  // ── Load escrow data ──────────────────────────────────────
  Future<void> _loadEscrowData() async {
    setState(() {
      _isLoading = true;
      _message = '';
    });
    try {
      final result = await ApiService.getEscrowDetails(widget.batchId);
      setState(() => _escrowData = result);
    } catch (e) {
      setState(() {
        _message = 'Error loading payment data: ${e.toString()}';
        _isError = true;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ── Request refund ────────────────────────────────────────
  Future<void> _requestRefund() async {
    setState(() {
      _isRefunding = true;
      _message = '';
    });
    try {
      final result = await ApiService.refundPayment(widget.batchId);
      setState(() {
        _message = result['success'] == true
            ? 'Refund processed successfully. Funds returned to buyer.'
            : 'Error: ${result['error']}';
        _isError = result['success'] != true;
      });
      if (result['success'] == true) _loadEscrowData();
    } catch (e) {
      setState(() {
        _message = 'Error: ${e.toString()}';
        _isError = true;
      });
    } finally {
      setState(() => _isRefunding = false);
    }
  }

  // ── Get colour for escrow state ───────────────────────────
  Color _getStateColor(String state) {
    switch (state.toLowerCase()) {
      case 'deposited':
        return const Color(0xFF2563EB);
      case 'released':
        return const Color(0xFF16A34A);
      case 'refunded':
        return const Color(0xFFF59E0B);
      default:
        return const Color(0xFF6B7280);
    }
  }

  // ── Get icon for escrow state ─────────────────────────────
  IconData _getStateIcon(String state) {
    switch (state.toLowerCase()) {
      case 'deposited':
        return Icons.lock_rounded;
      case 'released':
        return Icons.check_circle_rounded;
      case 'refunded':
        return Icons.reply_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F3864),
        foregroundColor: Colors.white,
        title: const Row(
          children: [
            Icon(Icons.payments_rounded, size: 22),
            SizedBox(width: 8),
            Text(
              'Payment Status',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _isLoading ? null : _loadEscrowData,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Batch ID header ────────────────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF1F3864).withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF1F3864).withOpacity(0.2),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.tag_rounded,
                    color: Color(0xFF1F3864),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.batchId,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: Color(0xFF1F3864),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // ── Loading ────────────────────────────────────
            if (_isLoading)
              const Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(color: Color(0xFF1F3864)),
                    SizedBox(height: 12),
                    Text(
                      'Loading payment data...',
                      style: TextStyle(color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
              ),

            // ── Message ────────────────────────────────────
            if (_message.isNotEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _isError
                      ? const Color(0xFFFEE2E2)
                      : const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _isError
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                  ),
                ),
                child: Text(
                  _message,
                  style: TextStyle(
                    color: _isError
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF16A34A),
                    fontSize: 13,
                  ),
                ),
              ),

            // ── No deposit ─────────────────────────────────
            if (!_isLoading &&
                _escrowData != null &&
                _escrowData!['hasDeposit'] == false) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.money_off_rounded,
                      size: 48,
                      color: Color(0xFF9CA3AF),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'No payment deposited yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'The buyer has not deposited payment for this batch yet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
                    ),
                  ],
                ),
              ),
            ],

            // ── Escrow details card ────────────────────────
            if (!_isLoading &&
                _escrowData != null &&
                _escrowData!['hasDeposit'] == true) ...[
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // ── State indicator ────────────────────
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        color: _getStateColor(
                          _escrowData!['state'] ?? '',
                        ).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _getStateColor(_escrowData!['state'] ?? ''),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _getStateIcon(_escrowData!['state'] ?? ''),
                            color: _getStateColor(_escrowData!['state'] ?? ''),
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _escrowData!['state'] ?? 'Unknown',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: _getStateColor(
                                    _escrowData!['state'] ?? '',
                                  ),
                                ),
                              ),
                              Text(
                                _getStateDescription(
                                  _escrowData!['state'] ?? '',
                                ),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF6B7280),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // ── Amount ─────────────────────────────
                    _amountCard(_escrowData!['balance'] ?? '0 ETH'),
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),

                    // ── Details ────────────────────────────
                    _detailRow(
                      'Buyer',
                      _formatAddress(_escrowData!['buyer'] ?? ''),
                    ),
                    _detailRow(
                      'Farmer',
                      _formatAddress(_escrowData!['farmer'] ?? ''),
                    ),
                    _detailRow(
                      'Deposited',
                      _formatTimestamp(_escrowData!['depositTime'] ?? '0'),
                    ),
                    const SizedBox(height: 20),

                    // ── Refund button (only if Deposited) ──
                    if (_escrowData!['state'] == 'Deposited')
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton.icon(
                          onPressed: _isRefunding ? null : _requestRefund,
                          icon: _isRefunding
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.reply_rounded),
                          label: Text(
                            _isRefunding
                                ? 'Processing refund...'
                                : 'Request Refund',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFDC2626),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),

                    // ── Released confirmation ──────────────
                    if (_escrowData!['state'] == 'Released')
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF16A34A)),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF16A34A),
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Payment successfully released to farmer after verification.',
                                style: TextStyle(
                                  color: Color(0xFF16A34A),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Helper widgets ─────────────────────────────────────────
  Widget _amountCard(String amount) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          const Text(
            'Escrow Amount',
            style: TextStyle(color: Color(0xFF6B7280), fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1F3864),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF111827),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getStateDescription(String state) {
    switch (state.toLowerCase()) {
      case 'deposited':
        return 'Funds locked — awaiting verification';
      case 'released':
        return 'Funds sent to farmer';
      case 'refunded':
        return 'Funds returned to buyer';
      default:
        return '';
    }
  }

  String _formatAddress(String address) {
    if (address.length < 10) return address;
    return '${address.substring(0, 10)}...${address.substring(address.length - 6)}';
  }

  String _formatTimestamp(String timestamp) {
    try {
      final ts = int.parse(timestamp);
      if (ts == 0) return 'Not yet';
      final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return timestamp;
    }
  }
}
