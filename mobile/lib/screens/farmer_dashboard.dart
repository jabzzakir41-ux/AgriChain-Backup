import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/blockchain_service.dart';
import '../widgets/status_badge.dart';
import 'login_screen.dart';

class FarmerDashboard extends StatefulWidget {
  final String walletAddress;
  const FarmerDashboard({super.key, required this.walletAddress});

  @override
  State<FarmerDashboard> createState() => _FarmerDashboardState();
}

class _FarmerDashboardState extends State<FarmerDashboard> {
  int _currentTab = 0;

  // Register form
  final _batchIdCtrl = TextEditingController();
  final _cropTypeCtrl = TextEditingController();
  final _gpsCtrl = TextEditingController();
  final _inputsCtrl = TextEditingController();
  final _quantityCtrl = TextEditingController();
  final _lookupCtrl = TextEditingController();

  bool _registering = false;
  bool _looking = false;
  bool _registered = false;
  String _message = '';
  bool _isError = false;
  Map<String, dynamic>? _batch;
  Map<String, dynamic>? _verifyData;

  final List<String> _cropTypes = [
    'Maize',
    'Soya',
    'Wheat',
    'Groundnuts',
    'Cotton',
    'Tobacco',
    'Sunflower',
    'Sorghum',
    'Rice',
    'Cassava',
    'Other',
  ];
  final List<String> _provinces = [
    'Lusaka',
    'Copperbelt',
    'Central',
    'Eastern',
    'Western',
    'Northern',
    'Southern',
    'Luapula',
    'Muchinga',
    'North-Western',
    'Other',
  ];
  String? _selectedCrop;
  String? _selectedProvince;

  Future<void> _register() async {
    final batchId = _batchIdCtrl.text.trim();
    final crop = _selectedCrop == 'Other'
        ? _cropTypeCtrl.text.trim()
        : (_selectedCrop ?? '');
    final province = _selectedProvince == 'Other'
        ? _gpsCtrl.text.trim()
        : (_selectedProvince ?? '');
    final qty = _quantityCtrl.text.trim();

    if (batchId.isEmpty || crop.isEmpty || province.isEmpty || qty.isEmpty) {
      setState(() {
        _message = 'Please fill in all required fields';
        _isError = true;
      });
      return;
    }

    setState(() {
      _registering = true;
      _message = '';
      _registered = false;
    });
    final result = await BlockchainService.registerProduce(
      batchId: batchId,
      cropType: crop,
      gpsCoordinates: province,
      inputsUsed: _inputsCtrl.text.trim(),
      quantity: int.tryParse(qty) ?? 0,
    );
    setState(() {
      _registering = false;
      if (result['success'] == true) {
        _registered = true;
        _message =
            'Registered! TX: ${result['transactionHash'].toString().substring(0, 20)}...';
        _isError = false;
        _batchIdCtrl.clear();
        _cropTypeCtrl.clear();
        _gpsCtrl.clear();
        _inputsCtrl.clear();
        _quantityCtrl.clear();
        _selectedCrop = null;
        _selectedProvince = null;
      } else {
        _message = 'Error: ${result['error']}';
        _isError = true;
      }
    });
  }

  Future<void> _lookup() async {
    if (_lookupCtrl.text.trim().isEmpty) return;
    setState(() {
      _looking = true;
      _batch = null;
      _verifyData = null;
      _message = '';
      _isError = false;
    });
    final batch = await BlockchainService.getBatch(_lookupCtrl.text.trim());
    if (batch != null) {
      final verify = await BlockchainService.getVerificationRecord(
        _lookupCtrl.text.trim(),
      );
      setState(() {
        _batch = batch;
        _verifyData = verify;
      });
    } else {
      setState(() {
        _message = 'Batch not found';
        _isError = true;
      });
    }
    setState(() => _looking = false);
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
            Icon(Icons.grass_rounded, size: 20),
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
            icon: Icon(Icons.add_circle_rounded),
            label: 'Register',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_rounded),
            label: 'My Batches',
          ),
        ],
      ),
      body: [_buildOverview(), _buildRegister(), _buildBatches()][_currentTab],
    );
  }

  Widget _buildOverview() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Wallet badge
          _walletBadge(
            'Farmer',
            const Color(0xFF16A34A),
            const Color(0xFFDCFCE7),
          ),
          const SizedBox(height: 20),
          const Text(
            'Dashboard',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Track your produce and registration progress',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 6),
          // Network badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFDCFCE7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.circle, color: Color(0xFF16A34A), size: 8),
                SizedBox(width: 6),
                Text(
                  'Blockchain Connected · Hardhat',
                  style: TextStyle(
                    color: Color(0xFF16A34A),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Stat cards row
          Row(
            children: [
              _statCard(
                '—',
                'Total Batches',
                'All time',
                Colors.white,
                const Color(0xFF1F3864),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Pending',
                'Awaiting review',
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
                'Verified',
                'Approved batches',
                const Color(0xFFF0FDF4),
                const Color(0xFF16A34A),
              ),
              const SizedBox(width: 12),
              _statCard(
                '—',
                'Payments',
                'Released to you',
                Colors.white,
                const Color(0xFF6B7280),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Quick Actions',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _actionCard(
                  Icons.add_circle_rounded,
                  'Register Batch',
                  const Color(0xFF1F3864),
                  () => setState(() => _currentTab = 1),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _actionCard(
                  Icons.search_rounded,
                  'Look Up Batch',
                  const Color(0xFF16A34A),
                  () => setState(() => _currentTab = 2),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRegister() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Register Produce',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Enter batch details and submit to the blockchain',
            style: TextStyle(fontSize: 13, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 20),

          // Card
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    color: Color(0xFF1F3864),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'New Produce Batch',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            'Fields marked * are required',
                            style: TextStyle(
                              color: Color(0x99FFFFFF),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'keccak256',
                          style: TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // MetaMask warning
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBEB),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFF0A500)),
                        ),
                        child: const Row(
                          children: [
                            Text('🔑', style: TextStyle(fontSize: 16)),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Transaction will be signed with your private key stored on this device.',
                                style: TextStyle(
                                  color: Color(0xFF7A5C00),
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      _label('Batch ID *'),
                      _input(
                        _batchIdCtrl,
                        'e.g. ZMB-MAIZE-2026-001',
                        Icons.tag_rounded,
                      ),
                      _label('Crop Type *'),
                      _dropdown(
                        _cropTypes,
                        _selectedCrop,
                        (v) => setState(() => _selectedCrop = v),
                        'Select crop type',
                      ),
                      if (_selectedCrop == 'Other') ...[
                        const SizedBox(height: 12),
                        _input(
                          _cropTypeCtrl,
                          'Enter crop type',
                          Icons.eco_rounded,
                        ),
                      ],
                      _label('Quantity (kg) *'),
                      _input(
                        _quantityCtrl,
                        'e.g. 5000',
                        Icons.scale_rounded,
                        type: TextInputType.number,
                      ),
                      _label('Origin Province *'),
                      _dropdown(
                        _provinces,
                        _selectedProvince,
                        (v) => setState(() => _selectedProvince = v),
                        'Select province',
                      ),
                      if (_selectedProvince == 'Other') ...[
                        const SizedBox(height: 12),
                        _input(
                          _gpsCtrl,
                          'Enter location',
                          Icons.location_on_rounded,
                        ),
                      ],
                      _label('Inputs Used'),
                      _input(
                        _inputsCtrl,
                        'e.g. CAN Fertilizer, Glyphosate',
                        Icons.science_rounded,
                      ),

                      if (_message.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 12),
                          padding: const EdgeInsets.all(12),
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

                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _registering
                              ? null
                              : (_registered
                                    ? () => setState(() {
                                        _registered = false;
                                        _message = '';
                                      })
                                    : _register),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _registering
                                ? const Color(0xFF9CA3AF)
                                : _registered
                                ? const Color(0xFF16A34A)
                                : const Color(0xFF1F3864),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _registering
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
                                  _registered
                                      ? '✅ Registered — Register Another?'
                                      : '⬆ Submit to Blockchain',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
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
      ),
    );
  }

  Widget _buildBatches() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'My Batches',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF111827),
            ),
          ),
          const Text(
            'Look up any batch by ID',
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
                        controller: _lookupCtrl,
                        onSubmitted: (_) => _lookup(),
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
                        onPressed: _looking ? null : _lookup,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1F3864),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _looking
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

          if (_batch != null) _buildBatchCard(_batch!),
        ],
      ),
    );
  }

  Widget _buildBatchCard(Map<String, dynamic> batch) {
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
              StatusBadge(status: batch['status'] ?? 'Unknown'),
            ],
          ),
          const Divider(height: 20),
          ...[
            ['Batch ID', batch['batchId']],
            ['Crop', batch['cropType']],
            ['Quantity', '${batch['quantity']} kg'],
            ['GPS', batch['gpsCoordinates']],
            ['Farmer', BlockchainService.formatAddress(batch['farmer'] ?? '')],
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
          if (_verifyData != null) ...[
            const Divider(height: 20),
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
              'Buyer Approved',
              _verifyData!['buyerApproved'] as bool? ?? false,
            ),
            _verifyRow(
              'Export Confirmed',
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
                    ? '✅ Fully Verified — Payment Released'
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
          ],
          const SizedBox(height: 16),
          // QR Code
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
                    data: batch['batchId'] ?? '',
                    version: QrVersions.auto,
                    size: 150,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  batch['batchId'] ?? '',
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

  Widget _walletBadge(String role, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: textColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(Icons.circle, color: textColor, size: 8),
          const SizedBox(width: 8),
          Text(
            'Connected as $role',
            style: TextStyle(
              color: textColor,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          Text(
            BlockchainService.formatAddress(widget.walletAddress),
            style: TextStyle(
              color: textColor,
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
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.06), blurRadius: 8),
          ],
        ),
        child: Column(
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
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: color,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Color(0xFF374151),
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    TextInputType type = TextInputType.text,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: type,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF1F3864), size: 20),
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
          borderSide: const BorderSide(color: Color(0xFF1F3864), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    );
  }

  Widget _dropdown(
    List<String> items,
    String? value,
    Function(String?) onChanged,
    String hint,
  ) {
    return DropdownButtonFormField<String>(
      value: value,
      onChanged: onChanged,
      decoration: InputDecoration(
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
          borderSide: const BorderSide(color: Color(0xFF1F3864), width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      hint: Text(
        hint,
        style: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
      ),
      items: items
          .map((e) => DropdownMenuItem(value: e, child: Text(e)))
          .toList(),
    );
  }

  @override
  void dispose() {
    _batchIdCtrl.dispose();
    _cropTypeCtrl.dispose();
    _gpsCtrl.dispose();
    _inputsCtrl.dispose();
    _quantityCtrl.dispose();
    _lookupCtrl.dispose();
    super.dispose();
  }
}
