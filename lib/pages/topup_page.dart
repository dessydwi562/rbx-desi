import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/gradient_button.dart';
import '../widgets/panel_card.dart';

final _rupiahFormat = NumberFormat.currency(
  locale: 'id_ID',
  symbol: 'Rp ',
  decimalDigits: 0,
);

enum TopUpStep { input, processing, qris, success, failed, timeout }

const List<int> _quickAmounts = [10000, 25000, 50000, 100000, 250000, 500000];

class TopUpPage extends StatefulWidget {
  const TopUpPage({super.key});

  @override
  State<TopUpPage> createState() => _TopUpPageState();
}

class _TopUpPageState extends State<TopUpPage> {
  final TextEditingController _amountController = TextEditingController(
    text: '10000',
  );

  TopUpStep _step = TopUpStep.input;
  String? _error;

  String? _orderId;
  int _orderAmount = 0;
  String? _expiresAt;

  Timer? _countdownTimer;
  String _countdown = '';

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _amountController.dispose();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    if (_expiresAt == null) return;

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final expires = DateTime.parse(_expiresAt!);
      final diff = expires.difference(DateTime.now());

      if (diff.isNegative) {
        setState(() => _countdown = 'Expired');
        _countdownTimer?.cancel();
        return;
      }

      final minutes = diff.inMinutes;
      final seconds = diff.inSeconds % 60;
      setState(
        () => _countdown = '$minutes:${seconds.toString().padLeft(2, '0')}',
      );
    });
  }

  Future<void> _handleSubmit() async {
    setState(() => _error = null);

    final amount = int.tryParse(_amountController.text);
    if (amount == null || amount < 1000) {
      setState(() => _error = 'Minimum top up is Rp 1,000.');
      return;
    }
    if (amount > 500000) {
      setState(() => _error = 'Maximum QRIS amount is Rp 500,000.');
      return;
    }

    setState(() => _step = TopUpStep.processing);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;

    final now = DateTime.now();
    setState(() {
      _orderId = 'QRIS-${now.millisecondsSinceEpoch}';
      _orderAmount = amount;
      _expiresAt = now.add(const Duration(minutes: 5)).toIso8601String();
      _step = TopUpStep.qris;
    });
    _startCountdown();
  }

  void _handlePaid() {
    final authProvider = context.read<AuthProvider>();
    if (authProvider.user == null) {
      setState(() {
        _step = TopUpStep.input;
        _error = 'Please log in again before topping up.';
      });
      return;
    }

    _countdownTimer?.cancel();
    authProvider.applyFakeTopUp(_orderAmount);
    context.go('/dashboard');
  }

  void _handleReset() {
    _countdownTimer?.cancel();
    setState(() {
      _step = TopUpStep.input;
      _error = null;
      _orderId = null;
      _orderAmount = 0;
      _expiresAt = null;
      _countdown = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('TOP UP', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            Text(
              'Top up via QRIS',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 4),
            Text(
              'Scan the QR code to top up your balance.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(0.1)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Current balance: ',
                    style: TextStyle(
                      color: AppTheme.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    _rupiahFormat.format(user.walletBalance),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            _buildStepContent(),
          ],
        ),
      ),
    );
  }

  Widget _buildStepContent() {
    switch (_step) {
      case TopUpStep.input:
        return _buildInputStep();
      case TopUpStep.processing:
        return _buildProcessingStep();
      case TopUpStep.qris:
        return _buildQrisStep();
      case TopUpStep.success:
        return _buildSuccessStep();
      case TopUpStep.failed:
        return _buildFailedStep();
      case TopUpStep.timeout:
        return _buildTimeoutStep();
    }
  }

  Widget _buildInputStep() {
    return Column(
      children: [
        PanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Top-up amount',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Row(
                  children: [
                    Text(
                      'Rp',
                      style: TextStyle(
                        color: AppTheme.textTertiary,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                        decoration: const InputDecoration(
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: '10000',
                        ),
                        onChanged: (v) {
                          final cleaned = v.replaceAll(RegExp(r'[^0-9]'), '');
                          if (cleaned != v) {
                            _amountController.value = TextEditingValue(
                              text: cleaned,
                              selection: TextSelection.collapsed(
                                offset: cleaned.length,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Minimum Rp 1,000, maximum Rp 500,000.',
                style: TextStyle(color: AppTheme.textMuted, fontSize: 11),
              ),
              const SizedBox(height: 16),
              const Text(
                'Quick amounts',
                style: TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _quickAmounts.map((qa) {
                  final isSelected = _amountController.text == qa.toString();
                  return GestureDetector(
                    onTap: () =>
                        setState(() => _amountController.text = qa.toString()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.violet.withOpacity(0.2)
                            : Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.violet.withOpacity(0.5)
                              : Colors.white.withOpacity(0.1),
                        ),
                      ),
                      child: Text(
                        _rupiahFormat.format(qa),
                        style: TextStyle(
                          color: isSelected
                              ? Colors.white
                              : AppTheme.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: AppTheme.rose, fontSize: 13),
                ),
              ],
              const SizedBox(height: 20),
              GradientButton(
                text: 'Continue to QRIS',
                onPressed: _handleSubmit,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildProcessingStep() {
    return PanelCard(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          const SizedBox(
            height: 48,
            width: 48,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: AppTheme.violet,
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Preparing QRIS payment...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Please wait a moment.',
            style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildQrisStep() {
    return Column(
      children: [
        PanelCard(
          child: Column(
            children: [
              const Text(
                'Scan QR Code',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Use an e-wallet or mobile banking app to scan',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: _FakeQrCode(seed: '${_orderId ?? 'QRIS'}:$_orderAmount'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        PanelCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Payment Details',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(0.1)),
                ),
                child: Column(
                  children: [
                    _DetailRow(
                      label: 'Amount',
                      value: _rupiahFormat.format(_orderAmount),
                    ),
                    const SizedBox(height: 12),
                    _DetailRow(label: 'Order ID', value: _orderId ?? '-'),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Status',
                          style: TextStyle(
                            color: AppTheme.textTertiary,
                            fontSize: 13,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppTheme.amber,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Text(
                              'Awaiting payment',
                              style: TextStyle(
                                color: AppTheme.amber,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (_countdown.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _DetailRow(label: 'Expires in', value: _countdown),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.violet.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppTheme.violet.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppTheme.violet.withOpacity(0.8),
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Complete the payment in your e-wallet or mobile banking app.',
                        style: TextStyle(color: AppTheme.violet, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GradientButton(text: 'I Already Paid', onPressed: _handlePaid),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: _handleReset,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.white.withOpacity(0.1)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(50),
                    ),
                  ),
                  child: const Text(
                    'Cancel & Go Back',
                    style: TextStyle(
                      color: AppTheme.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSuccessStep() {
    final user = context.read<AuthProvider>().user;
    return PanelCard(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.emerald.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.check_rounded,
              color: AppTheme.emerald,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Top Up Successful!',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your balance has been topped up by ${_rupiahFormat.format(_orderAmount)}',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            decoration: BoxDecoration(
              color: AppTheme.emerald.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.emerald.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Text(
                  'New balance:',
                  style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  _rupiahFormat.format(user?.walletBalance ?? 0),
                  style: const TextStyle(
                    color: AppTheme.emerald,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          GradientButton(text: 'Top Up Again', onPressed: _handleReset),
        ],
      ),
    );
  }

  Widget _buildFailedStep() {
    return PanelCard(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.rose.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.close_rounded,
              color: AppTheme.rose,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Payment Failed',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Payment could not be processed.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          GradientButton(text: 'Try Again', onPressed: _handleReset),
        ],
      ),
    );
  }

  Widget _buildTimeoutStep() {
    return PanelCard(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: AppTheme.amber.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.schedule_rounded,
              color: AppTheme.amber,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Not Yet Paid',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Payment was not detected within 5 minutes. Please create a new payment.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          GradientButton(text: 'Create New', onPressed: _handleReset),
        ],
      ),
    );
  }
}

class _FakeQrCode extends StatelessWidget {
  const _FakeQrCode({required this.seed});

  final String seed;

  static const int _size = 29;

  int get _seedValue => seed.codeUnits.fold<int>(0, (sum, code) => sum + code);

  bool _filled(int row, int col) {
    final value = _seedValue;
    final primary = (row * 17 + col * 31 + value) % 7;
    final secondary = (row * col + value + row * 3) % 11;
    return primary < 3 || secondary == 0;
  }

  bool _finder(int row, int col, int startRow, int startCol) {
    final r = row - startRow;
    final c = col - startCol;
    if (r < 0 || c < 0 || r > 6 || c > 6) return false;
    final border = r == 0 || c == 0 || r == 6 || c == 6;
    final center = r >= 2 && r <= 4 && c >= 2 && c <= 4;
    return border || center;
  }

  bool _separator(int row, int col, int startRow, int startCol) {
    return row >= startRow - 1 &&
        row <= startRow + 7 &&
        col >= startCol - 1 &&
        col <= startCol + 7 &&
        !_finder(row, col, startRow, startCol);
  }

  bool _timing(int row, int col) {
    return (row == 6 || col == 6) &&
        row > 7 &&
        col > 7 &&
        row < _size - 8 &&
        col < _size - 8;
  }

  bool _alignment(int row, int col) {
    final r = row - 20;
    final c = col - 20;
    if (r < 0 || c < 0 || r > 4 || c > 4) return false;
    return r == 0 || c == 0 || r == 4 || c == 4 || (r == 2 && c == 2);
  }

  bool _dark(int row, int col) {
    final topLeftFinder = _finder(row, col, 0, 0);
    final topRightFinder = _finder(row, col, 0, _size - 7);
    final bottomLeftFinder = _finder(row, col, _size - 7, 0);
    if (topLeftFinder || topRightFinder || bottomLeftFinder) return true;

    final nearFinder =
        _separator(row, col, 0, 0) ||
        _separator(row, col, 0, _size - 7) ||
        _separator(row, col, _size - 7, 0);
    if (nearFinder) return false;

    if (_timing(row, col)) return (row + col).isEven;
    if (_alignment(row, col)) return true;

    return _filled(row, col);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 220,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: _size,
        ),
        itemCount: _size * _size,
        itemBuilder: (_, index) {
          final row = index ~/ _size;
          final col = index % _size;
          final filled = _dark(row, col);
          return Container(
            margin: const EdgeInsets.all(0.7),
            decoration: BoxDecoration(
              color: filled ? Colors.black : Colors.white,
              borderRadius: BorderRadius.circular(1.2),
            ),
          );
        },
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(color: AppTheme.textTertiary, fontSize: 13),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
