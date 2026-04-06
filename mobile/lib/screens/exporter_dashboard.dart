import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/blockchain_service.dart';
import '../widgets/status_badge.dart';
import 'login_screen.dart';

class ExporterDashboard extends StatefulWidget {
  final String walletAddress;
  const ExporterDashboard({super.key, required this.walletAddress});

  @override
  State<ExporterDashboard> createState() => _ExporterDashboardState();
}

class _ExporterDashboardState extends State<ExporterDashboard> {
  int _currentTab = 0;
  final _batchIdCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  bool _loading = false;
  String _message = '';
  bool _isError = false;
  Map<String, dynamic>? _batch;
  Map<String, dynamic>? _verifyData;

  String _confirmState = 'idle';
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
      _confirmState = 'idle';
      _rejectState = 'idle';
    });

    final batch = await BlockchainService.getBatch(id);
    if (batch != null) {
      final verify = await BlockchainService.getVerificationRecord(id);
      setState(() {
        _batch = batch;
        _verifyData = verify;
        if (batch['status'] == 'Paid') _confirmState = 'done';
        if (batch['status'] == 'Disputed') _rejectState = 'done';
        if (verify != null && verify['exporterConfirmed'] == true)
          _confirmState = 'done';
      });
    } else {
      setState(() {
        _message = 'Batch not found. Please check the Batch ID.';
        _isError = true;
      });
    }
    setState(() => _loading = false);
  }

  Future<void> _confirm() async {
    setState(() {
      _confirmState = 'loading';
      _message = '';
    });
    final result = await BlockchainService.confirmExport(_batch!['batchId']);
    setState(() {
      if (result['success'] == true) {
        _confirmState = 'done';
        _message =
            '✅ Export confirmed! Payment released to farmer. TX: ${result['transactionHash'].toString().substring(0, 20)}...';
        _isError = false;
      } else {
        _confirmState = 'error';
        _message = 'Error: ${result['error']}';
        _isError = true;
      }
    });
  }

  Future<void> _reject() async {
    if (_reasonCtrl.text.trim().isEmpty) {
      setState(() {
        _message = 'Please enter a rejection reason';
        _isError = true;
      });
      return;
    }
    setState(() {
      _rejectState = 'loading';
      _message = '';
    });
    final result = await BlockchainService.rejectBatch(
      _batch!['batchId'],
      _reasonCtrl.text.trim(),
    );
    setState(() {
      if (result['success'] == true) {
        _rejectState = 'done';
        _message =
            '✅ Batch rejected. TX: ${result['transactionHash'].toString().substring(0, 20)}...';
        _isError = false;
      } else {
        _rejectState = 'error';
        _message = 'Error: ${result['error']}';
        _isError = true;
      }
    });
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
            icon: Icon(Icons.local_shipping_rounded),
            label: 'Verified',
          ),
        ],
      ),
      body: [_buildOverview(), _buildVerified()][_currentTab],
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
            'Exporter Dashboard',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Confirm verified produce for export readiness',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _statCard(
                '—',
                'Verified Batches',
                'Available for export',
                Colors.white,
                const Color(0xFF1F3864),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Awaiting Export',
                'Ready for confirmation',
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
                'Export Ready',
                'Confirmed successfully',
                const Color(0xFFEFF6FF),
                const Color(0xFF2563EB),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Payments',
                'Released to farmers',
                const Color(0xFFF0FDF4),
                const Color(0xFF16A34A),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Warning
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFF0A500)),
            ),
            child: const Row(
              children: [
                Text('⚠️', style: TextStyle(fontSize: 18)),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Confirming export automatically releases payment to the farmer. This cannot be undone.',
                    style: TextStyle(color: Color(0xFF7A5C00), fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _actionCard(
            Icons.local_shipping_rounded,
            'Review Verified Batches',
            const Color(0xFF1F3864),
            () => setState(() => _currentTab = 1),
          ),
        ],
      ),
    );
  }

  Widget _buildVerified() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Verified Batches',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Search and confirm batches ready for export',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),

          // Search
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
            ['GPS', b['gpsCoordinates']],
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

          if (_confirmState == 'done' || b['status'] == 'Paid')
            Container(
              margin: const EdgeInsets.only(top: 4, bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFDCFCE7),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF16A34A)),
              ),
              child: const Text(
                '✅ Export confirmed and payment released to farmer.',
                style: TextStyle(
                  color: Color(0xFF16A34A),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),

          const Divider(height: 20),

          // Warning
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFF0A500)),
            ),
            child: const Text(
              '⚠️ Confirming export releases payment automatically. Cannot be undone.',
              style: TextStyle(color: Color(0xFF7A5C00), fontSize: 12),
            ),
          ),

          // Private key note
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            child: const Text(
              '🔑 Transaction signed with your private key stored on device',
              style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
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

          // Confirm button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _confirmState == 'loading' || _confirmState == 'done'
                  ? null
                  : (_confirmState == 'error'
                        ? () => setState(() => _confirmState = 'idle')
                        : _confirm),
              style: ElevatedButton.styleFrom(
                backgroundColor: _confirmState == 'loading'
                    ? const Color(0xFF9CA3AF)
                    : _confirmState == 'done'
                    ? const Color(0xFF16A34A)
                    : _confirmState == 'error'
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF1F3864),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _confirmState == 'loading'
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        ),
                        SizedBox(width: 10),
                        Text('Signing transaction...'),
                      ],
                    )
                  : Text(
                      _confirmState == 'done'
                          ? '✅ Export Confirmed — Payment Released'
                          : _confirmState == 'error'
                          ? '⚠️ Failed — Tap to Retry'
                          : '✈ Confirm Export Ready',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),

          // Reject
          TextField(
            controller: _reasonCtrl,
            enabled: _rejectState != 'done',
            decoration: InputDecoration(
              hintText: 'Rejection reason e.g. Moisture content too high',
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
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              onPressed: _rejectState == 'loading' || _rejectState == 'done'
                  ? null
                  : (_rejectState == 'error'
                        ? () => setState(() => _rejectState = 'idle')
                        : _reject),
              style: ElevatedButton.styleFrom(
                backgroundColor: _rejectState == 'loading'
                    ? const Color(0xFF9CA3AF)
                    : _rejectState == 'done'
                    ? const Color(0xFF16A34A)
                    : _rejectState == 'error'
                    ? const Color(0xFFF59E0B)
                    : const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: _rejectState == 'loading'
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      _rejectState == 'done'
                          ? '✅ Batch Rejected'
                          : _rejectState == 'error'
                          ? '⚠️ Retry'
                          : '✖ Reject Batch',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 16),

          // QR code
          if (_verifyData != null) ...[
            const Divider(height: 8),
            const SizedBox(height: 12),
            const Text(
              'Verification Status',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Color(0xFF1F3864),
              ),
            ),
            const SizedBox(height: 8),
            _verifyRow(
              'Buyer Quality Approval',
              _verifyData!['buyerApproved'] as bool? ?? false,
            ),
            _verifyRow(
              'Exporter Confirmation',
              _verifyData!['exporterConfirmed'] as bool? ?? false,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: (_verifyData!['isFullyVerified'] as bool? ?? false)
                    ? const Color(0xFFDCFCE7)
                    : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (_verifyData!['isFullyVerified'] as bool? ?? false)
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFF0A500),
                ),
              ),
              child: Text(
                (_verifyData!['isFullyVerified'] as bool? ?? false)
                    ? '✅ Fully Verified — Payment Released to Farmer'
                    : '⏳ Awaiting Full Verification',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: (_verifyData!['isFullyVerified'] as bool? ?? false)
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF7A5C00),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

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

  Widget _verifyRow(String label, bool done) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(done ? '✅' : '⭕', style: const TextStyle(fontSize: 16)),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: done ? const Color(0xFF111827) : const Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  Widget _walletBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFDF2EC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF7B3F00).withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, color: Color(0xFF7B3F00), size: 8),
          const SizedBox(width: 8),
          const Text(
            'Connected as Exporter',
            style: TextStyle(
              color: Color(0xFF7B3F00),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          Text(
            BlockchainService.formatAddress(widget.walletAddress),
            style: const TextStyle(
              color: Color(0xFF7B3F00),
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
    _reasonCtrl.dispose();
    super.dispose();
  }
}
