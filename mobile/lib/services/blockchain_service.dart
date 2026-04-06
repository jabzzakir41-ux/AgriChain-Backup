import 'dart:convert';
import 'package:web3dart/web3dart.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class BlockchainService {
  static const String _rpcUrl = 'http://localhost:8545';

  static const String _produceRegistryAddress =
      '0x5FbDB2315678afecb367f032d93F642f64180aa3';
  static const String _verificationAddress =
      '0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512';
  static const String _paymentEscrowAddress =
      '0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0';

  static Web3Client get _client => Web3Client(_rpcUrl, http.Client());

  static final _registryAbi = ContractAbi.fromJson(
    jsonEncode([
      {
        "name": "registerProduce",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
          {"name": "cropType", "type": "string"},
          {"name": "gpsCoordinates", "type": "string"},
          {"name": "inputsUsed", "type": "string"},
          {"name": "quantity", "type": "uint256"},
          {"name": "ipfsCID", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "nonpayable",
      },
      {
        "name": "getBatch",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [
          {
            "name": "",
            "type": "tuple",
            "components": [
              {"name": "produceHash", "type": "bytes32"},
              {"name": "batchId", "type": "string"},
              {"name": "farmer", "type": "address"},
              {"name": "cropType", "type": "string"},
              {"name": "gpsCoordinates", "type": "string"},
              {"name": "inputsUsed", "type": "string"},
              {"name": "quantity", "type": "uint256"},
              {"name": "ipfsCID", "type": "string"},
              {"name": "timestamp", "type": "uint256"},
              {"name": "status", "type": "uint8"},
            ],
          },
        ],
        "stateMutability": "view",
      },
      {
        "name": "isFarmer",
        "type": "function",
        "inputs": [
          {"name": "account", "type": "address"},
        ],
        "outputs": [
          {"name": "", "type": "bool"},
        ],
        "stateMutability": "view",
      },
      {
        "name": "isBuyer",
        "type": "function",
        "inputs": [
          {"name": "account", "type": "address"},
        ],
        "outputs": [
          {"name": "", "type": "bool"},
        ],
        "stateMutability": "view",
      },
      {
        "name": "isExporter",
        "type": "function",
        "inputs": [
          {"name": "account", "type": "address"},
        ],
        "outputs": [
          {"name": "", "type": "bool"},
        ],
        "stateMutability": "view",
      },
      {
        "name": "admin",
        "type": "function",
        "inputs": [],
        "outputs": [
          {"name": "", "type": "address"},
        ],
        "stateMutability": "view",
      },
    ]),
    'ProduceRegistry',
  );

  static final _verificationAbi = ContractAbi.fromJson(
    jsonEncode([
      {
        "name": "requestVerification",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "nonpayable",
      },
      {
        "name": "approveQuality",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "nonpayable",
      },
      {
        "name": "confirmExport",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "nonpayable",
      },
      {
        "name": "rejectBatch",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
          {"name": "reason", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "nonpayable",
      },
      {
        "name": "getVerificationRecord",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [
          {
            "name": "",
            "type": "tuple",
            "components": [
              {"name": "batchId", "type": "string"},
              {"name": "buyer", "type": "address"},
              {"name": "exporter", "type": "address"},
              {"name": "buyerApproved", "type": "bool"},
              {"name": "exporterConfirmed", "type": "bool"},
              {"name": "buyerApprovalTime", "type": "uint256"},
              {"name": "exporterConfirmTime", "type": "uint256"},
              {"name": "isFullyVerified", "type": "bool"},
            ],
          },
        ],
        "stateMutability": "view",
      },
    ]),
    'VerificationContract',
  );

  static final _escrowAbi = ContractAbi.fromJson(
    jsonEncode([
      {
        "name": "depositPayment",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [],
        "stateMutability": "payable",
      },
      {
        "name": "hasDeposit",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [
          {"name": "", "type": "bool"},
        ],
        "stateMutability": "view",
      },
      {
        "name": "getEscrowBalance",
        "type": "function",
        "inputs": [
          {"name": "batchId", "type": "string"},
        ],
        "outputs": [
          {"name": "", "type": "uint256"},
        ],
        "stateMutability": "view",
      },
    ]),
    'PaymentEscrow',
  );

  // ═══════════════════════════════════════════════════════════
  //  PRIVATE KEY MANAGEMENT (using shared_preferences)
  // ═══════════════════════════════════════════════════════════

  static Future<void> savePrivateKey(String privateKey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('privateKey', privateKey);
  }

  static Future<String?> getPrivateKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('privateKey');
  }

  static Future<void> deletePrivateKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('privateKey');
  }

  static Future<EthPrivateKey?> getCredentials() async {
    final key = await getPrivateKey();
    if (key == null) return null;
    try {
      return EthPrivateKey.fromHex(key);
    } catch (e) {
      return null;
    }
  }

  static Future<String?> getWalletAddress() async {
    final creds = await getCredentials();
    if (creds == null) return null;
    return creds.address.hexEip55;
  }

  // ═══════════════════════════════════════════════════════════
  //  ROLE CHECKING
  // ═══════════════════════════════════════════════════════════

  static Future<String?> checkUserRole(String address) async {
    try {
      final client = _client;
      final contract = DeployedContract(
        _registryAbi,
        EthereumAddress.fromHex(_produceRegistryAddress),
      );
      final ethAddress = EthereumAddress.fromHex(address);

      final adminResult = await client.call(
        contract: contract,
        function: contract.function('admin'),
        params: [],
      );
      final adminAddress = adminResult[0] as EthereumAddress;
      if (adminAddress.hexEip55.toLowerCase() == address.toLowerCase()) {
        await client.dispose();
        return 'Admin';
      }

      final farmerResult = await client.call(
        contract: contract,
        function: contract.function('isFarmer'),
        params: [ethAddress],
      );
      if (farmerResult[0] as bool) {
        await client.dispose();
        return 'Farmer';
      }

      final buyerResult = await client.call(
        contract: contract,
        function: contract.function('isBuyer'),
        params: [ethAddress],
      );
      if (buyerResult[0] as bool) {
        await client.dispose();
        return 'Buyer';
      }

      final exporterResult = await client.call(
        contract: contract,
        function: contract.function('isExporter'),
        params: [ethAddress],
      );
      if (exporterResult[0] as bool) {
        await client.dispose();
        return 'Exporter';
      }

      await client.dispose();
      return null;
    } catch (e) {
      return null;
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  PRODUCE REGISTRY
  // ═══════════════════════════════════════════════════════════

  static Future<Map<String, dynamic>> registerProduce({
    required String batchId,
    required String cropType,
    required String gpsCoordinates,
    required String inputsUsed,
    required int quantity,
  }) async {
    try {
      final client = _client;
      final creds = await getCredentials();
      if (creds == null) throw Exception('No private key found');

      final contract = DeployedContract(
        _registryAbi,
        EthereumAddress.fromHex(_produceRegistryAddress),
      );

      final txHash = await client.sendTransaction(
        creds,
        Transaction.callContract(
          contract: contract,
          function: contract.function('registerProduce'),
          parameters: [
            batchId,
            cropType,
            gpsCoordinates,
            inputsUsed,
            BigInt.from(quantity),
            '',
          ],
        ),
        chainId: 31337,
      );

      await client.dispose();
      return {'success': true, 'transactionHash': txHash};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>?> getBatch(String batchId) async {
    try {
      final client = _client;
      final contract = DeployedContract(
        _registryAbi,
        EthereumAddress.fromHex(_produceRegistryAddress),
      );

      final result = await client.call(
        contract: contract,
        function: contract.function('getBatch'),
        params: [batchId],
      );

      await client.dispose();
      final batch = result[0] as List;
      final statusLabels = ['Pending', 'Verified', 'Paid', 'Disputed'];
      final statusIndex = (batch[9] as BigInt).toInt();

      return {
        'batchId': batch[1] as String,
        'farmer': (batch[2] as EthereumAddress).hexEip55,
        'cropType': batch[3] as String,
        'gpsCoordinates': batch[4] as String,
        'inputsUsed': batch[5] as String,
        'quantity': (batch[6] as BigInt).toString(),
        'timestamp': (batch[8] as BigInt).toString(),
        'status':
            statusLabels[statusIndex < statusLabels.length ? statusIndex : 0],
      };
    } catch (e) {
      return null;
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  VERIFICATION
  // ═══════════════════════════════════════════════════════════

  static Future<Map<String, dynamic>> requestVerification(
    String batchId,
  ) async => _sendVerificationTx('requestVerification', [batchId]);

  static Future<Map<String, dynamic>> approveQuality(String batchId) async =>
      _sendVerificationTx('approveQuality', [batchId]);

  static Future<Map<String, dynamic>> confirmExport(String batchId) async =>
      _sendVerificationTx('confirmExport', [batchId]);

  static Future<Map<String, dynamic>> rejectBatch(
    String batchId,
    String reason,
  ) async => _sendVerificationTx('rejectBatch', [batchId, reason]);

  static Future<Map<String, dynamic>> _sendVerificationTx(
    String functionName,
    List<dynamic> params,
  ) async {
    try {
      final client = _client;
      final creds = await getCredentials();
      if (creds == null) throw Exception('No private key found');

      final contract = DeployedContract(
        _verificationAbi,
        EthereumAddress.fromHex(_verificationAddress),
      );

      final txHash = await client.sendTransaction(
        creds,
        Transaction.callContract(
          contract: contract,
          function: contract.function(functionName),
          parameters: params,
        ),
        chainId: 31337,
      );

      await client.dispose();
      return {'success': true, 'transactionHash': txHash};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<Map<String, dynamic>?> getVerificationRecord(
    String batchId,
  ) async {
    try {
      final client = _client;
      final contract = DeployedContract(
        _verificationAbi,
        EthereumAddress.fromHex(_verificationAddress),
      );

      final result = await client.call(
        contract: contract,
        function: contract.function('getVerificationRecord'),
        params: [batchId],
      );

      await client.dispose();
      final record = result[0] as List;

      return {
        'batchId': record[0] as String,
        'buyer': (record[1] as EthereumAddress).hexEip55,
        'exporter': (record[2] as EthereumAddress).hexEip55,
        'buyerApproved': record[3] as bool,
        'exporterConfirmed': record[4] as bool,
        'buyerApprovalTime': (record[5] as BigInt).toString(),
        'exporterConfirmTime': (record[6] as BigInt).toString(),
        'isFullyVerified': record[7] as bool,
      };
    } catch (e) {
      return null;
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  PAYMENT ESCROW
  // ═══════════════════════════════════════════════════════════

  static Future<Map<String, dynamic>> depositPayment(
    String batchId,
    double amountInEther,
  ) async {
    try {
      final client = _client;
      final creds = await getCredentials();
      if (creds == null) throw Exception('No private key found');

      final contract = DeployedContract(
        _escrowAbi,
        EthereumAddress.fromHex(_paymentEscrowAddress),
      );

      final amountInWei = BigInt.from(amountInEther * 1e18);

      final txHash = await client.sendTransaction(
        creds,
        Transaction.callContract(
          contract: contract,
          function: contract.function('depositPayment'),
          parameters: [batchId],
          value: EtherAmount.inWei(amountInWei),
        ),
        chainId: 31337,
      );

      await client.dispose();
      return {'success': true, 'transactionHash': txHash};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  static Future<bool> hasDeposit(String batchId) async {
    try {
      final client = _client;
      final contract = DeployedContract(
        _escrowAbi,
        EthereumAddress.fromHex(_paymentEscrowAddress),
      );
      final result = await client.call(
        contract: contract,
        function: contract.function('hasDeposit'),
        params: [batchId],
      );
      await client.dispose();
      return result[0] as bool;
    } catch (e) {
      return false;
    }
  }

  // ═══════════════════════════════════════════════════════════
  //  UTILITY
  // ═══════════════════════════════════════════════════════════

  static Future<bool> isNodeRunning() async {
    try {
      final client = _client;
      await client.getBlockNumber();
      await client.dispose();
      return true;
    } catch (e) {
      return false;
    }
  }

  static String formatAddress(String address) {
    if (address.length < 10) return address;
    return '${address.substring(0, 10)}...${address.substring(address.length - 6)}';
  }

  static String formatTimestamp(String timestamp) {
    try {
      final ts = int.parse(timestamp);
      if (ts == 0) return 'Not yet';
      final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
      return '${dt.day}/${dt.month}/${dt.year} ${dt.hour}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Unknown';
    }
  }
}
