// ─────────────────────────────────────────────────────────────
//  api_service.dart — Student 4
//  This file handles all HTTP calls from the Flutter app
//  to Student 2's Express backend.
//  Every screen in the app uses this service to talk to
//  the blockchain through the backend API.
// ─────────────────────────────────────────────────────────────

import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  // ── Base URL ───────────────────────────────────────────────
  // For local testing, use your computer's local IP address
  // instead of localhost if testing on a real Android device.
  // For emulator use: http://10.0.2.2:3000
  // For real device use: http://YOUR_COMPUTER_IP:3000
  //static const String baseUrl = 'http://10.0.2.2:3000';
  static const String baseUrl = 'http://localhost:3000';

  // ── Headers ───────────────────────────────────────────────
  static const Map<String, String> headers = {
    'Content-Type': 'application/json',
  };

  // ═══════════════════════════════════════════════════════════
  //  HEALTH CHECK
  // ═══════════════════════════════════════════════════════════

  /// Check if the backend server is running
  static Future<bool> checkHealth() async {
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/health'))
          .timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  PRODUCE FUNCTIONS
  // ═══════════════════════════════════════════════════════════

  /// Register a new produce batch on the blockchain
  static Future<Map<String, dynamic>> registerProduce({
    required String batchId,
    required String cropType,
    required String gpsCoordinates,
    required String inputsUsed,
    required int quantity,
    String ipfsCID = '',
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/produce/register'),
      headers: headers,
      body: jsonEncode({
        'batchId': batchId,
        'cropType': cropType,
        'gpsCoordinates': gpsCoordinates,
        'inputsUsed': inputsUsed,
        'quantity': quantity,
        'ipfsCID': ipfsCID,
      }),
    );
    return jsonDecode(response.body);
  }

  /// Get full details of a produce batch
  static Future<Map<String, dynamic>> getBatch(String batchId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/produce/$batchId'));
    return jsonDecode(response.body);
  }

  /// Verify whether produce data is authentic
  static Future<Map<String, dynamic>> verifyProduce({
    required String batchId,
    required String farmer,
    required String cropType,
    required String gpsCoordinates,
    required String inputsUsed,
    required int quantity,
    required String ipfsCID,
    required String timestamp,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/produce/verify'),
      headers: headers,
      body: jsonEncode({
        'batchId': batchId,
        'farmer': farmer,
        'cropType': cropType,
        'gpsCoordinates': gpsCoordinates,
        'inputsUsed': inputsUsed,
        'quantity': quantity,
        'ipfsCID': ipfsCID,
        'timestamp': timestamp,
      }),
    );
    return jsonDecode(response.body);
  }

  /// Get the current status of a batch
  static Future<Map<String, dynamic>> getStatus(String batchId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/produce/status/$batchId'),
    );
    return jsonDecode(response.body);
  }

  /// Dispute a produce batch
  static Future<Map<String, dynamic>> disputeBatch({
    required String batchId,
    required String reason,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/produce/dispute'),
      headers: headers,
      body: jsonEncode({'batchId': batchId, 'reason': reason}),
    );
    return jsonDecode(response.body);
  }

  // ═══════════════════════════════════════════════════════════
  //  VERIFICATION FUNCTIONS
  // ═══════════════════════════════════════════════════════════

  /// Open a verification request for a batch
  static Future<Map<String, dynamic>> requestVerification(
    String batchId,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/verify/request'),
      headers: headers,
      body: jsonEncode({'batchId': batchId}),
    );
    return jsonDecode(response.body);
  }

  /// Buyer approves produce quality
  static Future<Map<String, dynamic>> approveQuality(String batchId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/verify/approve'),
      headers: headers,
      body: jsonEncode({'batchId': batchId}),
    );
    return jsonDecode(response.body);
  }

  /// Exporter confirms export readiness
  static Future<Map<String, dynamic>> confirmExport(String batchId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/verify/confirm'),
      headers: headers,
      body: jsonEncode({'batchId': batchId}),
    );
    return jsonDecode(response.body);
  }

  /// Reject a batch with a reason
  static Future<Map<String, dynamic>> rejectBatch({
    required String batchId,
    required String reason,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/verify/reject'),
      headers: headers,
      body: jsonEncode({'batchId': batchId, 'reason': reason}),
    );
    return jsonDecode(response.body);
  }

  /// Get the verification record for a batch
  static Future<Map<String, dynamic>> getVerificationRecord(
    String batchId,
  ) async {
    final response = await http.get(Uri.parse('$baseUrl/api/verify/$batchId'));
    return jsonDecode(response.body);
  }

  // ═══════════════════════════════════════════════════════════
  //  PAYMENT FUNCTIONS
  // ═══════════════════════════════════════════════════════════

  /// Buyer deposits payment into escrow
  static Future<Map<String, dynamic>> depositPayment({
    required String batchId,
    required double amountInEther,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/payment/deposit'),
      headers: headers,
      body: jsonEncode({'batchId': batchId, 'amountInEther': amountInEther}),
    );
    return jsonDecode(response.body);
  }

  /// Buyer requests a refund
  static Future<Map<String, dynamic>> refundPayment(String batchId) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/payment/refund'),
      headers: headers,
      body: jsonEncode({'batchId': batchId}),
    );
    return jsonDecode(response.body);
  }

  /// Get escrow details for a batch
  static Future<Map<String, dynamic>> getEscrowDetails(String batchId) async {
    final response = await http.get(Uri.parse('$baseUrl/api/payment/$batchId'));
    return jsonDecode(response.body);
  }
}
