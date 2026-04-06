import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/blockchain_service.dart';
import 'farmer_dashboard.dart';
import 'buyer_dashboard.dart';
import 'exporter_dashboard.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _keyController = TextEditingController();
  bool _isLoading = false;
  bool _obscureKey = true;
  bool _nodeOnline = false;
  String _error = '';

  // Hardhat test accounts for quick login
  final List<Map<String, String>> _testAccounts = [
    {
      'label': 'Farmer (test1)',
      'key':
          '0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d',
      'color': 'green',
    },
    {
      'label': 'Buyer (test2)',
      'key':
          '0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a',
      'color': 'blue',
    },
    {
      'label': 'Exporter (test3)',
      'key':
          '0x7c852118294e51e653712a81e05800f419141751be58f605c371e15141b007a6',
      'color': 'orange',
    },
  ];

  @override
  void initState() {
    super.initState();
    _checkNode();
    _checkSavedKey();
  }

  Future<void> _checkNode() async {
    final online = await BlockchainService.isNodeRunning();
    if (mounted) setState(() => _nodeOnline = online);
  }

  Future<void> _checkSavedKey() async {
    final key = await BlockchainService.getPrivateKey();
    if (key != null && key.isNotEmpty) {
      _keyController.text = key;
    }
  }

  Future<void> _handleLogin() async {
    final key = _keyController.text.trim();
    if (key.isEmpty) {
      setState(() => _error = 'Please enter your private key');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = '';
    });

    try {
      await BlockchainService.savePrivateKey(key);
      final address = await BlockchainService.getWalletAddress();
      if (address == null) {
        setState(() {
          _error = 'Invalid private key format';
          _isLoading = false;
        });
        return;
      }

      final role = await BlockchainService.checkUserRole(address);
      if (role == null) {
        setState(() {
          _error =
              'Wallet $address is not registered. Ask the admin to register you.';
          _isLoading = false;
        });
        return;
      }

      if (!mounted) return;

      if (role == 'Farmer') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => FarmerDashboard(walletAddress: address),
          ),
        );
      } else if (role == 'Buyer') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => BuyerDashboard(walletAddress: address),
          ),
        );
      } else if (role == 'Exporter') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ExporterDashboard(walletAddress: address),
          ),
        );
      } else {
        setState(() {
          _error = 'Admin role not supported on mobile yet';
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Error: ${e.toString()}';
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 32),

              // Logo
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F3864),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Column(
                  children: [
                    Icon(
                      Icons.agriculture_rounded,
                      size: 64,
                      color: Colors.white,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'AgriChain',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Transparent Agricultural Supply Chain',
                      style: TextStyle(fontSize: 13, color: Color(0xFFBDD7EE)),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Node status
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _nodeOnline
                      ? const Color(0xFFDCFCE7)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _nodeOnline
                        ? const Color(0xFF16A34A)
                        : const Color(0xFFDC2626),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _nodeOnline ? Icons.circle : Icons.circle_outlined,
                      color: _nodeOnline
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFDC2626),
                      size: 12,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _nodeOnline
                            ? 'Blockchain connected · Hardhat Local'
                            : 'Blockchain offline — start Hardhat node first',
                        style: TextStyle(
                          color: _nodeOnline
                              ? const Color(0xFF16A34A)
                              : const Color(0xFFDC2626),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _checkNode,
                      child: Icon(
                        Icons.refresh,
                        color: _nodeOnline
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFDC2626),
                        size: 18,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Private key input
              const Text(
                'Private Key',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _keyController,
                obscureText: _obscureKey,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: InputDecoration(
                  hintText: '0x...',
                  hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
                  prefixIcon: const Icon(
                    Icons.key_rounded,
                    color: Color(0xFF1F3864),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureKey
                          ? Icons.visibility_rounded
                          : Icons.visibility_off_rounded,
                      color: const Color(0xFF6B7280),
                    ),
                    onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(
                      color: Color(0xFF1F3864),
                      width: 2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your private key is stored securely on this device only and never sent anywhere.',
                style: TextStyle(fontSize: 11, color: Color(0xFF9CA3AF)),
              ),
              const SizedBox(height: 20),

              // Error
              if (_error.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFDC2626)),
                  ),
                  child: Text(
                    _error,
                    style: const TextStyle(
                      color: Color(0xFFDC2626),
                      fontSize: 13,
                    ),
                  ),
                ),

              // Login button
              SizedBox(
                height: 54,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1F3864),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isLoading
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                            SizedBox(width: 12),
                            Text('Detecting role...'),
                          ],
                        )
                      : const Text(
                          'Connect to Blockchain',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 28),

              // Quick login test accounts
              const Text(
                'Quick Login — Test Accounts',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF374151),
                ),
              ),
              const SizedBox(height: 8),
              ..._testAccounts.map((acc) {
                final color = acc['color'] == 'green'
                    ? const Color(0xFF16A34A)
                    : acc['color'] == 'blue'
                    ? const Color(0xFF2563EB)
                    : const Color(0xFFD97706);
                final bg = acc['color'] == 'green'
                    ? const Color(0xFFDCFCE7)
                    : acc['color'] == 'blue'
                    ? const Color(0xFFDBEAFE)
                    : const Color(0xFFFEF3C7);
                return GestureDetector(
                  onTap: () =>
                      setState(() => _keyController.text = acc['key']!),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: bg,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            acc['label']!,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${acc['key']!.substring(0, 18)}...',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 12,
                          color: color,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }
}
