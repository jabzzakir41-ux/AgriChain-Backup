import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/blockchain_service.dart';
import '../widgets/status_badge.dart';
import 'login_screen.dart';

class BuyerDashboard extends StatefulWidget {
  final String walletAddress;
  const BuyerDashboard({super.key, required this.walletAddress});

  @override
  State<BuyerDashboard> createState() => _BuyerDashboardState();
}

class _BuyerDashboardState extends State<BuyerDashboard> {
  int _currentTab = 0;
  final _batchIdCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  bool _loading = false;
  String _message = '';
  bool _isError = false;
  Map<String, dynamic>? _batch;
  Map<String, dynamic>? _verifyData;
  bool _hasDeposit = false;

  // Action states
  String _verifyState = 'idle'; // idle | loading | done | error
  String _approveState = 'idle';
  String _depositState = 'idle';
  String _rejectState = 'idle';

  Future<void> _search() async {
    final id = _batchIdCtrl.text.trim();
    if (id.isEmpty) return;
    setState(() {
      _loading = true;
      _batch = null;
      _verifyData = null;
      _message = '';
      _isError = false;
      _verifyState = 'idle';
      _approveState = 'idle';
      _depositState = 'idle';
      _rejectState = 'idle';
    });

    final batch = await BlockchainService.getBatch(id);
    if (batch != null) {
      final verify = await BlockchainService.getVerificationRecord(id);
      final deposit = await BlockchainService.hasDeposit(id);
      setState(() {
        _batch = batch;
        _verifyData = verify;
        _hasDeposit = deposit;
        if (batch['status'] == 'Disputed') _rejectState = 'done';
        if (verify != null && verify['buyerApproved'] == true) {
          _approveState = 'done';
          _verifyState = 'done';
        }
        if (deposit) _depositState = 'done';
      });
    } else {
      setState(() {
        _message = 'Batch not found. Please check the Batch ID.';
        _isError = true;
      });
    }
    setState(() => _loading = false);
  }

  Future<void> _runAction(
    String actionName,
    List<dynamic> args,
    String stateKey,
  ) async {
    setState(() {
      _setActionState(stateKey, 'loading');
      _message = '';
    });
    Map<String, dynamic> result;
    try {
      if (actionName == 'requestVerification')
        result = await BlockchainService.requestVerification(args[0]);
      else if (actionName == 'approveQuality')
        result = await BlockchainService.approveQuality(args[0]);
      else if (actionName == 'rejectBatch')
        result = await BlockchainService.rejectBatch(args[0], args[1]);
      else if (actionName == 'depositPayment')
        result = await BlockchainService.depositPayment(args[0], args[1]);
      else
        result = {'success': false, 'error': 'Unknown action'};

      setState(() {
        if (result['success'] == true) {
          _setActionState(stateKey, 'done');
          _message =
              '✅ Success! TX: ${result['transactionHash'].toString().substring(0, 20)}...';
          _isError = false;
        } else {
          _setActionState(stateKey, 'error');
          _message = 'Error: ${result['error']}';
          _isError = true;
        }
      });
    } catch (e) {
      setState(() {
        _setActionState(stateKey, 'error');
        _message = 'Error: $e';
        _isError = true;
      });
    }
  }

  void _setActionState(String key, String value) {
    if (key == 'verify') _verifyState = value;
    if (key == 'approve') _approveState = value;
    if (key == 'deposit') _depositState = value;
    if (key == 'reject') _rejectState = value;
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
            Icon(Icons.agriculture_rounded, size: 20),
            SizedBox(width: 8),
            Text('AgriChain', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          PopupMenuButton(
            icon: const Icon(Icons.more_vert),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 18),
                    SizedBox(width: 8),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
            onSelected: (v) {
              if (v == 'logout') {
                BlockchainService.deletePrivateKey();
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTab,
        onTap: (i) => setState(() {
          _currentTab = i;
          _message = '';
        }),
        selectedItemColor: const Color(0xFF1F3864),
        unselectedItemColor: const Color(0xFF6B7280),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_rounded),
            label: 'Overview',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.pending_actions_rounded),
            label: 'Pending',
          ),
        ],
      ),
      body: [_buildOverview(), _buildPending()][_currentTab],
    );
  }

  Widget _buildOverview() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _walletBadge(),
          const SizedBox(height: 20),
          const Text(
            'Buyer Dashboard',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Review produce quality and manage approval workflow',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _statCard(
                '—',
                'Total Batches',
                'Available for review',
                Colors.white,
                const Color(0xFF1F3864),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Pending Review',
                'Awaiting approval',
                const Color(0xFFFFFBEB),
                const Color(0xFFD97706),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _statCard(
                '—',
                'Approved',
                'Quality confirmed',
                const Color(0xFFF0FDF4),
                const Color(0xFF16A34A),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Deposited',
                'Payments in escrow',
                Colors.white,
                const Color(0xFF2563EB),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 12),
          _actionCard(
            Icons.pending_actions_rounded,
            'Review Pending Batches',
            const Color(0xFF1F3864),
            () => setState(() => _currentTab = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildPending() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Pending Batches',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Search and review batches awaiting your approval',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),

          // Search card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _batchIdCtrl,
                        onSubmitted: (_) => _search(),
                        decoration: InputDecoration(
                          hintText: 'Enter Batch ID',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: Color(0xFF1F3864),
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFFE5E7EB),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: Color(0xFF1F3864),
                              width: 2,
                            ),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _search,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1F3864),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _loading
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Search'),
                      ),
                    ),
                  ],
                ),
                if (_message.isNotEmpty && _batch == null)
                  Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFDC2626)),
                    ),
                    child: Text(
                      _message,
                      style: const TextStyle(
                        color: Color(0xFFDC2626),
                        fontSize: 13,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          if (_batch != null) _buildBatchCard(),
        ],
      ),
    );
  }

  Widget _buildBatchCard() {
    final b = _batch!;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Batch Details',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Color(0xFF111827),
                ),
              ),
              StatusBadge(status: b['status'] ?? 'Unknown'),
            ],
          ),
          const Divider(height: 20),
          ...[
            ['Batch ID', b['batchId']],
            ['Farmer', BlockchainService.formatAddress(b['farmer'] ?? '')],
            ['Crop', b['cropType']],
            ['Quantity', '${b['quantity']} kg'],
            ['Origin', b['gpsCoordinates']],
          ].map(
            (row) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 80,
                    child: Text(
                      row[0]!,
                      style: const TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row[1] ?? '—',
                      style: const TextStyle(
                        color: Color(0xFF111827),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_approveState == 'done' ||
              b['status'] == 'Verified' ||
              b['status'] == 'Paid')
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF16A34A)),
              ),
              child: const Text(
                '✅ Quality has been approved for this batch.',
                style: TextStyle(
                  color: Color(0xFF16A34A),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          const Divider(height: 20),

          // MetaMask warning
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFF0A500)),
            ),
            child: const Text(
              '🔑 Transactions signed with your private key stored on device',
              style: TextStyle(color: Color(0xFF7A5C00), fontSize: 12),
            ),
          ),

          if (_message.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _isError
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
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

          // Actions
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                  'Request Verify',
                  _verifyState,
                  'verify',
                  const Color(0xFF2563EB),
                  () => _runAction('requestVerification', [
                    b['batchId'],
                  ], 'verify'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionBtn(
                  'Approve',
                  _approveState,
                  'approve',
                  const Color(0xFF16A34A),
                  () => _runAction('approveQuality', [b['batchId']], 'approve'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Deposit row
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _amountCtrl,
                  enabled: _depositState != 'done',
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: _depositState == 'done'
                        ? 'Already deposited'
                        : 'Amount in ETH',
                    prefixIcon: const Icon(
                      Icons.paid_rounded,
                      color: Color(0xFF1F3864),
                      size: 20,
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF8FAFC),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: Color(0xFF1F3864),
                        width: 2,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed:
                      _depositState == 'loading' || _depositState == 'done'
                      ? null
                      : () => _runAction('depositPayment', [
                          b['batchId'],
                          double.tryParse(_amountCtrl.text.trim()) ?? 0.0,
                        ], 'deposit'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _depositState == 'done'
                        ? const Color(0xFF16A34A)
                        : _depositState == 'error'
                        ? const Color(0xFFDC2626)
                        : const Color(0xFF1F3864),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _depositState == 'loading'
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          _depositState == 'done'
                              ? '✅'
                              : _depositState == 'error'
                              ? '⚠️'
                              : 'Deposit',
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Reject row
          TextField(
            controller: _reasonCtrl,
            enabled: _rejectState != 'done',
            decoration: InputDecoration(
              hintText: 'Rejection reason (required to reject)',
              prefixIcon: const Icon(
                Icons.cancel_rounded,
                color: Color(0xFFDC2626),
                size: 20,
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: Color(0xFFDC2626),
                  width: 2,
                ),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _actionBtn(
            '✖ Reject Batch',
            _rejectState,
            'reject',
            const Color(0xFFDC2626),
            () {
              if (_reasonCtrl.text.trim().isEmpty) {
                setState(() {
                  _message = 'Please enter a rejection reason';
                  _isError = true;
                });
                return;
              }
              _runAction('rejectBatch', [
                b['batchId'],
                _reasonCtrl.text.trim(),
              ], 'reject');
            },
          ),
          const SizedBox(height: 12),

          // QR code
          Center(
            child: Column(
              children: [
                const Text(
                  '📱 QR Code',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Color(0xFF1F3864),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: QrImageView(
                    data: b['batchId'] ?? '',
                    version: QrVersions.auto,
                    size: 140,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  b['batchId'] ?? '',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(
    String label,
    String state,
    String stateKey,
    Color color,
    VoidCallback onTap,
  ) {
    final isLoading = state == 'loading';
    final isDone = state == 'done';
    final isError = state == 'error';
    return SizedBox(
      width: double.infinity,
      height: 46,
      child: ElevatedButton(
        onPressed: isLoading || isDone
            ? null
            : (isError
                  ? () => setState(() => _setActionState(stateKey, 'idle'))
                  : onTap),
        style: ElevatedButton.styleFrom(
          backgroundColor: isLoading
              ? const Color(0xFF9CA3AF)
              : isDone
              ? const Color(0xFF16A34A)
              : isError
              ? const Color(0xFFDC2626)
              : color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                isDone
                    ? '✅ Done'
                    : isError
                    ? '⚠️ Retry'
                    : label,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
      ),
    );
  }

  Widget _walletBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF16A34A).withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, color: Color(0xFF16A34A), size: 8),
          const SizedBox(width: 8),
          const Text(
            'Connected as Buyer',
            style: TextStyle(
              color: Color(0xFF16A34A),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          Text(
            BlockchainService.formatAddress(widget.walletAddress),
            style: const TextStyle(
              color: Color(0xFF16A34A),
              fontFamily: 'monospace',
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard(
    String value,
    String label,
    String sub,
    Color bg,
    Color textColor,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 12),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            Text(
              sub,
              style: const TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionCard(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: color,
              ),
            ),
            const Spacer(),
            Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _batchIdCtrl.dispose();
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }
}
