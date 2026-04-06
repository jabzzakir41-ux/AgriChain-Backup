// ─────────────────────────────────────────────────────────────
//  tracking_screen.dart — Student 4
//  Shows the full tracking history of a produce batch.
//  Displays a QR code that encodes the batchId for scanning.
//  Also includes a QR scanner so buyers can scan a batch QR
//  code and instantly pull up its details.
// ─────────────────────────────────────────────────────────────

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../services/api_service.dart';
import '../widgets/status_badge.dart';
import '../widgets/qr_code_widget.dart';

class TrackingScreen extends StatefulWidget {
  final String batchId;

  const TrackingScreen({super.key, required this.batchId});

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> {
  // ── State ─────────────────────────────────────────────────
  bool _isLoading = false;
  bool _showScanner = false;
  Map<String, dynamic>? _batchData;
  Map<String, dynamic>? _verifyData;
  String _message = '';
  bool _isError = false;
  String _currentBatchId = '';

  @override
  void initState() {
    super.initState();
    _currentBatchId = widget.batchId;
    if (_currentBatchId.isNotEmpty) {
      _loadBatchData();
    }
  }

  // ── Load batch data ───────────────────────────────────────
  Future<void> _loadBatchData() async {
    setState(() {
      _isLoading = true;
      _message = '';
    });
    try {
      final batch = await ApiService.getBatch(_currentBatchId);
      final verify = await ApiService.getVerificationRecord(_currentBatchId);
      setState(() {
        _batchData = batch;
        _verifyData = verify;
      });
    } catch (e) {
      setState(() {
        _message = 'Error loading batch: ${e.toString()}';
        _isError = true;
      });
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // ── Handle QR scan result ─────────────────────────────────
  void _onQrScanned(BarcodeCapture capture) {
    final barcodes = capture.barcodes;
    if (barcodes.isNotEmpty) {
      final scannedValue = barcodes.first.rawValue ?? '';
      if (scannedValue.isNotEmpty) {
        setState(() {
          _currentBatchId = scannedValue;
          _showScanner = false;
        });
        _loadBatchData();
      }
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
            Icon(Icons.qr_code_scanner_rounded, size: 22),
            SizedBox(width: 8),
            Text(
              'Track & Verify',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(
              _showScanner
                  ? Icons.close_rounded
                  : Icons.qr_code_scanner_rounded,
            ),
            onPressed: () => setState(() => _showScanner = !_showScanner),
            tooltip: _showScanner ? 'Close Scanner' : 'Scan QR Code',
          ),
        ],
      ),
      body: _showScanner ? _buildScanner() : _buildTrackingView(),
    );
  }

  // ── QR Scanner view ───────────────────────────────────────
  Widget _buildScanner() {
    return Stack(
      children: [
        MobileScanner(onDetect: _onQrScanned),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF2E75B6), width: 3),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          bottom: 40,
          left: 0,
          right: 0,
          child: const Text(
            'Point camera at a produce batch QR code',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
            ),
          ),
        ),
      ],
    );
  }

  // ── Tracking view ─────────────────────────────────────────
  Widget _buildTrackingView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Scan button ──────────────────────────────────
          OutlinedButton.icon(
            onPressed: () => setState(() => _showScanner = true),
            icon: const Icon(Icons.qr_code_scanner_rounded),
            label: const Text('Scan a QR Code'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF1F3864),
              side: const BorderSide(color: Color(0xFF1F3864)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
          const SizedBox(height: 20),

          // ── Loading indicator ────────────────────────────
          if (_isLoading)
            const Center(
              child: Column(
                children: [
                  CircularProgressIndicator(color: Color(0xFF1F3864)),
                  SizedBox(height: 12),
                  Text(
                    'Loading from blockchain...',
                    style: TextStyle(color: Color(0xFF6B7280)),
                  ),
                ],
              ),
            ),

          // ── Error message ────────────────────────────────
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

          // ── QR Code ──────────────────────────────────────
          if (_currentBatchId.isNotEmpty && !_isLoading) ...[
            Center(child: QrCodeWidget(batchId: _currentBatchId, size: 200)),
            const SizedBox(height: 20),
          ],

          // ── Batch details ─────────────────────────────────
          if (_batchData != null && !_isLoading) ...[
            _sectionCard(
              title: 'Batch Details',
              icon: Icons.inventory_2_rounded,
              children: [
                _detailRow('Batch ID', _batchData!['batchId'] ?? ''),
                _detailRow('Crop', _batchData!['cropType'] ?? ''),
                _detailRow('Quantity', '${_batchData!['quantity'] ?? ''} kg'),
                _detailRow('GPS', _batchData!['gpsCoordinates'] ?? ''),
                _detailRow('Inputs', _batchData!['inputsUsed'] ?? ''),
                _detailRow('Farmer', _batchData!['farmer'] ?? ''),
                _detailRow(
                  'Registered',
                  _formatTimestamp(_batchData!['timestamp'] ?? '0'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Text(
                      'Status: ',
                      style: TextStyle(
                        color: Color(0xFF6B7280),
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    StatusBadge(status: _batchData!['status'] ?? 'Unknown'),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // ── Verification details ──────────────────────────
          if (_verifyData != null && !_isLoading) ...[
            _sectionCard(
              title: 'Verification Status',
              icon: Icons.verified_rounded,
              children: [
                _verificationStep(
                  'Buyer Quality Approval',
                  _verifyData!['buyerApproved'] == true,
                  _verifyData!['buyer'] ?? '',
                  _verifyData!['buyerApprovalTime'] ?? '0',
                ),
                const SizedBox(height: 12),
                _verificationStep(
                  'Exporter Confirmation',
                  _verifyData!['exporterConfirmed'] == true,
                  _verifyData!['exporter'] ?? '',
                  _verifyData!['exporterConfirmTime'] ?? '0',
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      _verifyData!['isFullyVerified'] == true
                          ? Icons.check_circle_rounded
                          : Icons.pending_rounded,
                      color: _verifyData!['isFullyVerified'] == true
                          ? const Color(0xFF16A34A)
                          : const Color(0xFFF59E0B),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _verifyData!['isFullyVerified'] == true
                          ? 'Fully Verified — Payment Released'
                          : 'Awaiting Full Verification',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: _verifyData!['isFullyVerified'] == true
                            ? const Color(0xFF16A34A)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],

          // ── Refresh button ────────────────────────────────
          if (_currentBatchId.isNotEmpty)
            OutlinedButton.icon(
              onPressed: _isLoading ? null : _loadBatchData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh from Blockchain'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF1F3864),
                side: const BorderSide(color: Color(0xFF1F3864)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Helper widgets ─────────────────────────────────────────
  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: const Color(0xFF1F3864), size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Color(0xFF1F3864),
                ),
              ),
            ],
          ),
          const Divider(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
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

  Widget _verificationStep(
    String label,
    bool done,
    String address,
    String timestamp,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          done
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color: done ? const Color(0xFF16A34A) : const Color(0xFF9CA3AF),
          size: 20,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  color: done
                      ? const Color(0xFF111827)
                      : const Color(0xFF6B7280),
                ),
              ),
              if (done && address.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '${address.substring(0, 10)}...${address.substring(address.length - 6)}',
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: Color(0xFF6B7280),
                  ),
                ),
                Text(
                  _formatTimestamp(timestamp),
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF9CA3AF),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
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
