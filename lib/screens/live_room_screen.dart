import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart'
    show RTCVideoRenderer, RTCVideoView, RTCVideoViewObjectFit;

import '../data/calyx_store.dart';
import '../models/calyx_models.dart';
import '../theme/calyx_theme.dart';
import '../widgets/calyx_widgets.dart' show CalyxAvatar;

Future<void> showLiveLobbySheet(BuildContext context, CalyxStore store) async {
  await store.refreshLiveRooms();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) {
      return _LiveLobbySheet(store: store);
    },
  );
}

void openActiveLiveRoom(BuildContext context, CalyxStore store) {
  store.setLiveMinimized(false);
  Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => LiveRoomScreen(store: store)));
}

class CalyxLevelBadge extends StatelessWidget {
  const CalyxLevelBadge({super.key, required this.level, this.compact = false});

  final int level;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final int lv = level.clamp(0, 50);
    final bool highTier = lv >= 30;
    final bool midTier = lv >= 10;
    final Color borderColor = lv >= 40
        ? const Color(0xFFFBBF24)
        : (midTier
              ? const Color(0xFF10B981)
              : const Color(0xFF34D399).withValues(alpha: 0.7));
    final List<Color> bgColors = lv == 0
        ? <Color>[const Color(0xFF13221D), const Color(0xFF0F172A)]
        : highTier
        ? <Color>[const Color(0xFF064E3B), const Color(0xFF78350F)]
        : <Color>[const Color(0xFF065F46), const Color(0xFF0F3D2E)];
    final double iconSize = compact ? 11 : 13.5;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 5 : 7,
        vertical: compact ? 1.5 : 2.5,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: bgColors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: lv >= 40 ? 1.4 : 1.0),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CustomPaint(
            size: Size(iconSize, iconSize),
            painter: _CalyxDiamondPainter(level: lv),
          ),
          SizedBox(width: compact ? 3 : 4),
          Text(
            'LV $lv',
            style: TextStyle(
              color: lv >= 30 ? const Color(0xFFFDE68A) : Colors.white,
              fontSize: compact ? 9 : 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalyxDiamondPainter extends CustomPainter {
  _CalyxDiamondPainter({required this.level});

  final int level;

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Rect rect = Rect.fromLTWH(0, 0, w, h);

    // Golden-Green gradient evolving by level (0..50)
    final Color c1 = level == 0
        ? const Color(0xFF6EE7B7)
        : (level >= 30 ? const Color(0xFFFBBF24) : const Color(0xFF10B981));
    final Color c2 = level >= 20
        ? const Color(0xFFF59E0B)
        : const Color(0xFF34D399);

    final Paint fill = Paint()
      ..shader = LinearGradient(
        colors: <Color>[c1, c2],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect)
      ..style = PaintingStyle.fill;

    final Paint rim = Paint()
      ..color = level >= 30 ? const Color(0xFFFEF08A) : const Color(0xFFA7F3D0)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.09).clamp(0.8, 1.4)
      ..strokeJoin = StrokeJoin.round;

    final Path shape = Path();
    if (level < 10) {
      // LV 0-9: Sleek Emerald-Gold Prism Triangle
      shape
        ..moveTo(w * 0.50, h * 0.08)
        ..lineTo(w * 0.92, h * 0.88)
        ..lineTo(w * 0.08, h * 0.88)
        ..close();
    } else if (level < 30) {
      // LV 10-29: Classic Cut Emerald-Gold Diamond
      shape
        ..moveTo(w * 0.25, h * 0.14)
        ..lineTo(w * 0.75, h * 0.14)
        ..lineTo(w * 0.96, h * 0.42)
        ..lineTo(w * 0.50, h * 0.94)
        ..lineTo(w * 0.04, h * 0.42)
        ..close();
    } else {
      // LV 30-50: Royal Multi-Faceted Golden-Green Hexagon Gem
      shape
        ..moveTo(w * 0.50, h * 0.04)
        ..lineTo(w * 0.92, h * 0.28)
        ..lineTo(w * 0.92, h * 0.72)
        ..lineTo(w * 0.50, h * 0.96)
        ..lineTo(w * 0.08, h * 0.72)
        ..lineTo(w * 0.08, h * 0.28)
        ..close();
    }

    canvas.drawPath(shape, fill);
    canvas.drawPath(shape, rim);

    // Inner facet lines for LV >= 10
    if (level >= 10) {
      final Paint facet = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7;
      canvas.drawLine(
        Offset(w * 0.50, h * 0.14),
        Offset(w * 0.50, h * 0.92),
        facet,
      );
      canvas.drawLine(
        Offset(w * 0.10, h * 0.42),
        Offset(w * 0.90, h * 0.42),
        facet,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CalyxDiamondPainter oldDelegate) =>
      oldDelegate.level != level;
}

class CalyxVerifiedBadge extends StatelessWidget {
  const CalyxVerifiedBadge({super.key, this.tier = '', this.size = 15});

  final String tier;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (tier) {
      'business' => const Color(0xFF0EA5E9),
      'official' => const Color(0xFFF59E0B),
      _ => context.calyx.accent,
    };
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Tooltip(
        message: tier.isEmpty
            ? 'Verified CalyxChat Account'
            : 'Verified ${tier[0].toUpperCase()}${tier.substring(1)}',
        child: Icon(Icons.verified_rounded, color: color, size: size),
      ),
    );
  }
}

class _RegionCurrency {
  const _RegionCurrency({
    required this.code,
    required this.symbol,
    required this.flag,
    required this.country,
    required this.ratePerUsd,
    required this.localMethods,
  });

  final String code;
  final String symbol;
  final String flag;
  final String country;
  final double ratePerUsd;
  final String localMethods;
}

const List<_RegionCurrency> _kRegionCurrencies = <_RegionCurrency>[
  _RegionCurrency(
    code: 'PKR',
    symbol: 'Rs ',
    flag: '🇵🇰',
    country: 'Pakistan',
    ratePerUsd: 280.0,
    localMethods: 'JazzCash · Easypaisa · Raast / Bank',
  ),
  _RegionCurrency(
    code: 'QAR',
    symbol: 'QAR ',
    flag: '🇶🇦',
    country: 'Qatar',
    ratePerUsd: 3.65,
    localMethods: 'QPay · Sadad · Qatar Bank Transfer',
  ),
  _RegionCurrency(
    code: 'USD',
    symbol: '\$',
    flag: '🇺🇸',
    country: 'United States / Global',
    ratePerUsd: 1.0,
    localMethods: 'ACH · Wire · Cash App',
  ),
  _RegionCurrency(
    code: 'AED',
    symbol: 'AED ',
    flag: '🇦🇪',
    country: 'UAE',
    ratePerUsd: 3.67,
    localMethods: 'Apple Pay · Botim · UAE Bank',
  ),
  _RegionCurrency(
    code: 'SAR',
    symbol: 'SAR ',
    flag: '🇸🇦',
    country: 'Saudi Arabia',
    ratePerUsd: 3.75,
    localMethods: 'Mada · STC Pay · Saudi Bank',
  ),
  _RegionCurrency(
    code: 'GBP',
    symbol: '£',
    flag: '🇬🇧',
    country: 'United Kingdom',
    ratePerUsd: 0.79,
    localMethods: 'Faster Payments · UK Bank',
  ),
  _RegionCurrency(
    code: 'EUR',
    symbol: '€',
    flag: '🇪🇺',
    country: 'Europe',
    ratePerUsd: 0.92,
    localMethods: 'SEPA · iDEAL · Klarna',
  ),
  _RegionCurrency(
    code: 'INR',
    symbol: '₹',
    flag: '🇮🇳',
    country: 'India',
    ratePerUsd: 84.0,
    localMethods: 'UPI · PhonePe · Paytm',
  ),
];

_RegionCurrency _detectRegionCurrency(BuildContext context) {
  final Locale locale = Localizations.localeOf(context);
  final String cc = (locale.countryCode ?? '').toUpperCase();
  final int offsetMin = DateTime.now().timeZoneOffset.inMinutes;
  String code = 'USD';
  if (cc == 'PK' || offsetMin == 300) {
    code = 'PKR';
  } else if (cc == 'QA' || cc == 'BH' || cc == 'KW') {
    code = 'QAR';
  } else if (cc == 'AE' || offsetMin == 240) {
    code = 'AED';
  } else if (cc == 'SA') {
    code = 'SAR';
  } else if (cc == 'GB') {
    code = 'GBP';
  } else if (cc == 'IN' || offsetMin == 330) {
    code = 'INR';
  } else if (<String>{'DE', 'FR', 'IT', 'ES', 'NL', 'BE', 'AT'}.contains(cc)) {
    code = 'EUR';
  } else if (offsetMin == 180) {
    code = 'QAR';
  }
  return _kRegionCurrencies.firstWhere(
    (_RegionCurrency r) => r.code == code,
    orElse: () => _kRegionCurrencies[2],
  );
}

String _formatLocalPrice(double usdPrice, _RegionCurrency region) {
  final double val = usdPrice * region.ratePerUsd;
  final String fixed = val.toStringAsFixed(2);
  final List<String> parts = fixed.split('.');
  final String intPart = parts[0].replaceAllMapped(
    RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
    (Match m) => '${m[1]},',
  );
  return '${region.symbol}$intPart.${parts[1]}';
}

Future<void> showWalletSheet(BuildContext context, CalyxStore store) async {
  await store.refreshWalletRequests();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (BuildContext ctx) => _GetCoinsSheet(store: store),
  );
}

class _GetCoinsSheet extends StatefulWidget {
  const _GetCoinsSheet({required this.store});

  final CalyxStore store;

  @override
  State<_GetCoinsSheet> createState() => _GetCoinsSheetState();
}

class _GetCoinsSheetState extends State<_GetCoinsSheet> {
  static const List<Map<String, dynamic>> _packs = <Map<String, dynamic>>[
    <String, dynamic>{'coins': 5, 'bonus': 27, 'usd': 0.0714},
    <String, dynamic>{'coins': 70, 'bonus': 39, 'usd': 1.00},
    <String, dynamic>{'coins': 350, 'bonus': 47, 'usd': 5.00},
    <String, dynamic>{'coins': 700, 'bonus': 47, 'usd': 10.00},
    <String, dynamic>{'coins': 1400, 'bonus': 47, 'usd': 20.00},
    <String, dynamic>{'coins': 3500, 'bonus': 47, 'usd': 50.00},
    <String, dynamic>{'coins': 7000, 'bonus': 47, 'usd': 100.00},
    <String, dynamic>{'coins': 17500, 'bonus': 47, 'usd': 250.00},
  ];

  int _selectedIdx = 0;
  int _walletTab = 0; // 0: Coins, 1: Diamonds & Payouts, 2: Income+
  int _diamonds = 2500;
  String _withdrawMethod = 'PayPal';
  final TextEditingController _customCoinsCtrl = TextEditingController();
  final TextEditingController _withdrawDestCtrl = TextEditingController();
  final List<String> _txHistory = <String>[
    '💎 +2,500 Diamonds from LIVE Gifts',
    '🪙 +500 Welcome Coins',
  ];
  _RegionCurrency? _region;

  @override
  void dispose() {
    _customCoinsCtrl.dispose();
    _withdrawDestCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _region ??= _detectRegionCurrency(context);
  }

  void _pickRegion() {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            children: <Widget>[
              Text(
                'Select Region / Currency',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ..._kRegionCurrencies.map((_RegionCurrency r) {
                final bool sel = r.code == _region?.code;
                return ListTile(
                  leading: Text(r.flag, style: const TextStyle(fontSize: 24)),
                  title: Text('${r.country} (${r.code})'),
                  subtitle: Text(
                    r.localMethods,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  trailing: sel
                      ? Icon(Icons.check_circle_rounded, color: c.accent)
                      : null,
                  onTap: () {
                    setState(() => _region = r);
                    Navigator.of(ctx).pop();
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }

  void _openHistoryAndAdmin() {
    widget.store.refreshWalletRequests();
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return AnimatedBuilder(
          animation: widget.store,
          builder: (BuildContext _, __) {
            final List<WalletRechargeRequest> list =
                widget.store.walletRequests;
            final bool isAdmin = widget.store.isCurrentUserAdmin;
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.72,
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isAdmin
                            ? 'Recharge Requests & Admin Approvals'
                            : 'Recharge History',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: list.isEmpty
                            ? Center(
                                child: Text(
                                  'No recharge requests yet.',
                                  style: TextStyle(color: c.textSecondary),
                                ),
                              )
                            : ListView.separated(
                                itemCount: list.length,
                                separatorBuilder: (_, __) =>
                                    const Divider(height: 12),
                                itemBuilder: (BuildContext _, int i) {
                                  final WalletRechargeRequest r = list[i];
                                  final Color stColor = r.status == 'approved'
                                      ? c.accent
                                      : (r.status == 'rejected'
                                            ? c.danger
                                            : Colors.amber);
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      '🪙 ${r.coins} (+${r.bonus}) · ${r.localPrice}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${r.userName} · ${r.paymentMethod}\nRef: ${r.reference}',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    isThreeLine: true,
                                    trailing: isAdmin && r.status == 'pending'
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              IconButton(
                                                tooltip:
                                                    'Approve & Credit Coins',
                                                icon: Icon(
                                                  Icons.check_circle_rounded,
                                                  color: c.accent,
                                                ),
                                                onPressed: () async {
                                                  await widget.store
                                                      .approveWalletRequest(
                                                        r.id,
                                                      );
                                                },
                                              ),
                                              IconButton(
                                                tooltip: 'Reject',
                                                icon: Icon(
                                                  Icons.cancel_rounded,
                                                  color: c.danger,
                                                ),
                                                onPressed: () async {
                                                  await widget.store
                                                      .rejectWalletRequest(
                                                        r.id,
                                                      );
                                                },
                                              ),
                                            ],
                                          )
                                        : Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: stColor.withValues(
                                                alpha: 0.16,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              r.status.toUpperCase(),
                                              style: TextStyle(
                                                color: stColor,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openPaymentMethods(
    Map<String, dynamic> pack,
    _RegionCurrency region,
    String localPrice,
  ) {
    final CalyxColors c = context.calyx;
    final int coins = pack['coins'] as int;
    final int bonus = pack['bonus'] as int;
    final List<Map<String, String>> methods = <Map<String, String>>[
      <String, String>{
        'name': 'Credit / Debit Card (Visa / Mastercard)',
        'sub': 'Global · Instant card checkout via Stripe',
        'icon': '💳',
      },
      <String, String>{
        'name': 'Apple Pay / Google Pay',
        'sub': 'Fast mobile wallet checkout',
        'icon': '📱',
      },
      <String, String>{
        'name': 'PayPal',
        'sub': 'Global PayPal account',
        'icon': '🅿️',
      },
      <String, String>{
        'name': 'Local Payment (${region.country})',
        'sub': region.localMethods,
        'icon': region.flag,
      },
      <String, String>{
        'name': 'Crypto (USDT TRC20 / TON)',
        'sub': 'Borderless global transfer',
        'icon': '💎',
      },
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Pay $localPrice for $coins (+$bonus) Coins',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select your payment method (${region.flag} ${region.code})',
                  style: TextStyle(color: c.textSecondary, fontSize: 12),
                ),
                const SizedBox(height: 12),
                ...methods.map((Map<String, String> m) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(
                      m['icon']!,
                      style: const TextStyle(fontSize: 24),
                    ),
                    title: Text(
                      m['name']!,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      m['sub']!,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showPaymentReferenceDialog(
                        coins: coins,
                        bonus: bonus,
                        currency: region.code,
                        localPrice: localPrice,
                        paymentMethod: m['name']!,
                      );
                    },
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showPaymentReferenceDialog({
    required int coins,
    required int bonus,
    required String currency,
    required String localPrice,
    required String paymentMethod,
  }) {
    final TextEditingController refCtrl = TextEditingController();
    final CalyxColors c = context.calyx;
    showDialog<void>(
      context: context,
      builder: (BuildContext dCtx) {
        return AlertDialog(
          backgroundColor: c.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Confirm Recharge Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '$coins (+$bonus) Coins · $localPrice\nMethod: $paymentMethod',
                style: TextStyle(color: c.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: refCtrl,
                decoration: const InputDecoration(
                  labelText: 'Transaction ID / Payment Reference',
                  hintText: 'e.g. TXN-948271 or Last 4 digits',
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Coins will be added to your wallet after payment verification/approval.',
                style: TextStyle(color: c.textMuted, fontSize: 11),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final String ref = refCtrl.text.trim();
                if (ref.isEmpty) return;
                Navigator.of(dCtx).pop();
                final bool ok = await widget.store.submitRechargeRequest(
                  coins: coins,
                  bonus: bonus,
                  currency: currency,
                  localPrice: localPrice,
                  paymentMethod: paymentMethod,
                  reference: ref,
                );
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        ok
                            ? 'Recharge request submitted! Pending verification.'
                            : 'Unable to submit request.',
                      ),
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(backgroundColor: c.accent),
              child: const Text('Submit'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final _RegionCurrency region = _region ?? _detectRegionCurrency(context);
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext ctx, _) {
        final CalyxColors c = ctx.calyx;
        final int coins = widget.store.currentCoins;
        final bool verified = widget.store.isCurrentUserVerified;
        final String tier = widget.store.currentVerifiedTier;
        final Map<String, dynamic> selectedPack = _packs[_selectedIdx];
        final String selectedLocalPrice = _formatLocalPrice(
          selectedPack['usd'] as double,
          region,
        );

        const List<Map<String, String>> tiers = <Map<String, String>>[
          <String, String>{
            'id': 'creator',
            'title': 'Creator Verified',
            'desc': 'Emerald badge in chats & Live Rooms',
          },
          <String, String>{
            'id': 'business',
            'title': 'Business Verified',
            'desc': 'Sky-blue badge for shops & brands',
          },
          <String, String>{
            'id': 'official',
            'title': 'Official Gold',
            'desc': 'Gold badge for public figures',
          },
        ];

        return Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: c.cardBorder),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                        ),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                      const Expanded(
                        child: Text(
                          'Get Coins',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _pickRegion,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: c.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.cardBorder),
                          ),
                          child: Text(
                            '${region.flag} ${region.code}',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Recharge History / Admin',
                        icon: const Icon(Icons.receipt_long_rounded, size: 20),
                        onPressed: _openHistoryAndAdmin,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(
                        value: 0,
                        label: Text('Coins', style: TextStyle(fontSize: 11.5)),
                      ),
                      ButtonSegment<int>(
                        value: 1,
                        label: Text('Diamonds', style: TextStyle(fontSize: 11.5)),
                      ),
                      ButtonSegment<int>(
                        value: 2,
                        label: Text('Income+', style: TextStyle(fontSize: 11.5)),
                      ),
                    ],
                    selected: <int>{_walletTab},
                    onSelectionChanged: (Set<int> v) =>
                        setState(() => _walletTab = v.first),
                  ),
                  const SizedBox(height: 10),
                  if (_walletTab == 1) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'LIVE Diamonds Balance',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '💎 $_diamonds  (≈ \$${(_diamonds * 0.005).toStringAsFixed(2)})',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _diamonds < 100
                            ? null
                            : () async {
                                final bool ok = await widget.store.topUpCoins(
                                  100,
                                );
                                if (ok && mounted) {
                                  setState(() {
                                    _diamonds -= 100;
                                    _txHistory.insert(
                                      0,
                                      '🔄 Exchanged 100 Diamonds → 100 Coins',
                                    );
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        '100 Diamonds converted to 100 Coins!',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.swap_horiz_rounded),
                        label: const Text('Exchange 100 Diamonds → 100 Coins'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _withdrawMethod,
                      decoration: const InputDecoration(
                        labelText: 'Payout Method (Min \$10 · KYC 18+)',
                        isDense: true,
                      ),
                      items: const <String>[
                        'PayPal',
                        'Bank Wire Transfer',
                        'Payoneer',
                      ]
                          .map(
                            (String m) => DropdownMenuItem<String>(
                              value: m,
                              child: Text(m),
                            ),
                          )
                          .toList(),
                      onChanged: (String? v) {
                        if (v != null) setState(() => _withdrawMethod = v);
                      },
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _withdrawDestCtrl,
                      decoration: InputDecoration(
                        labelText: '$_withdrawMethod Account / Email / IBAN',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _diamonds < 2000
                            ? null
                            : () {
                                final String dest = _withdrawDestCtrl.text
                                    .trim();
                                if (dest.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Enter payout account details first.',
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                setState(() {
                                  _diamonds -= 2000;
                                  _txHistory.insert(
                                    0,
                                    '💸 Withdraw \$10.00 via $_withdrawMethod ($dest)',
                                  );
                                });
                                _withdrawDestCtrl.clear();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Withdrawal of \$10.00 submitted to $_withdrawMethod!',
                                    ),
                                  ),
                                );
                              },
                        style: FilledButton.styleFrom(backgroundColor: c.accent),
                        child: const Text('Withdraw \$10.00 (2,000 Diamonds)'),
                      ),
                    ),
                  ] else if (_walletTab == 2) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Income+ Summary',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '• Creator Rewards (RPM \$0.85)\n• LIVE Subscriptions & Super Fans\n• Paid Video Series & Affiliate',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Transaction & Payout History',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ..._txHistory.map((String tx) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          tx,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }),
                  ] else ...<Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.canvas,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: <Widget>[
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Coin balance',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: <Widget>[
                                const Text(
                                  '🪙',
                                  style: TextStyle(fontSize: 22),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '$coins',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (verified) ...<Widget>[
                                  const SizedBox(width: 6),
                                  CalyxVerifiedBadge(tier: tier, size: 18),
                                ],
                              ],
                            ),
                          ],
                        ),
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            CalyxLevelBadge(level: widget.store.currentLevel),
                            const SizedBox(height: 4),
                            Text(
                              '${widget.store.currentXp} XP',
                              style: TextStyle(
                                color: c.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (widget.store.currentLevel > 0 ||
                                widget.store.currentXp > 0)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: InkWell(
                                  onTap: () async {
                                    final bool ok = await widget.store
                                        .resetMyLevelToZero();
                                    if (mounted) {
                                      setState(() {});
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? 'Level & Diamond reset to 0!'
                                                : 'Unable to reset level.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: Text(
                                    'Reset to LV 0',
                                    style: TextStyle(
                                      color: c.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.pinkAccent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.pinkAccent.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Bonus Roses & Coins on first recharge',
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Get Rose x3 in your backpack + bonus coins on your first top-up!',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Text('🌹x3', style: TextStyle(fontSize: 22)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Recharge (${region.flag} ${region.country})',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          childAspectRatio: 1.48,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: _packs.length,
                    itemBuilder: (BuildContext _, int i) {
                      final Map<String, dynamic> p = _packs[i];
                      final int packCoins = p['coins'] as int;
                      final int bonus = p['bonus'] as int;
                      final String priceStr = _formatLocalPrice(
                        p['usd'] as double,
                        region,
                      );
                      final bool selected = i == _selectedIdx;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _selectedIdx = i),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.pinkAccent.withValues(alpha: 0.1)
                                : c.canvas,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: selected
                                  ? Colors.pinkAccent
                                  : c.cardBorder,
                              width: selected ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    const Text(
                                      '🪙',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      '$packCoins',
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      '+$bonus',
                                      style: const TextStyle(
                                        color: Colors.pinkAccent,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  priceStr,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Testing Mode: Coins are free to buy instantly. Payment methods are also available below for preview.',
                    style: TextStyle(color: c.textMuted, fontSize: 10.5),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () async {
                        final int totalCoins =
                            (selectedPack['coins'] as int) +
                            (selectedPack['bonus'] as int);
                        final bool ok = await widget.store.topUpCoins(
                          totalCoins,
                        );
                        if (mounted) {
                          setState(() {});
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok
                                    ? '+$totalCoins Coins added (Free Testing)!'
                                    : 'Unable to add coins.',
                              ),
                            ),
                          );
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: c.accent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        'Free Buy (Testing) · +${(selectedPack['coins'] as int) + (selectedPack['bonus'] as int)} Coins',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton(
                      onPressed: () => _openPaymentMethods(
                        selectedPack,
                        region,
                        selectedLocalPrice,
                      ),
                      child: Text(
                        'Payment Methods · $selectedLocalPrice',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Verified Badges',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...tiers.map((Map<String, String> t) {
                    final bool active = verified && tier == t['id'];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: active ? c.accent : c.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          CalyxVerifiedBadge(tier: t['id']!, size: 22),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  t['title']!,
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  t['desc']!,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: active
                                ? null
                                : () async {
                                    final bool ok = await widget.store
                                        .activateVerifiedBadge(t['id']!);
                                    if (ctx.mounted && ok) {
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            '${t['title']} activated!',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            child: Text(active ? 'Active' : 'Activate'),
                          ),
                        ],
                      ),
                    );
                  }),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class LiveMiniBar extends StatelessWidget {
  const LiveMiniBar({super.key, required this.store});

  final CalyxStore store;

  @override
  Widget build(BuildContext context) {
    final LiveRoom? room = store.activeLiveRoom;
    if (room == null || !store.isLiveMinimized) {
      return const SizedBox.shrink();
    }
    final CalyxColors c = context.calyx;
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[c.surfaceElevated, c.accent],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
          ),
          borderRadius: BorderRadius.circular(14),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.redAccent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'LIVE',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InkWell(
                onTap: () => openActiveLiveRoom(context, store),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      room.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    Text(
                      '${room.participantCount} in room · Tap to return',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              onPressed: store.toggleLoungeMute,
              icon: Icon(
                store.isLoungeMuted ? Icons.mic_off_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 20,
              ),
              tooltip: store.isLoungeMuted ? 'Unmute' : 'Mute',
            ),
            IconButton(
              onPressed: () => openActiveLiveRoom(context, store),
              icon: const Icon(
                Icons.open_in_full_rounded,
                color: Colors.white,
                size: 19,
              ),
              tooltip: 'Open Live Room',
            ),
            IconButton(
              onPressed: store.leaveActiveLiveRoom,
              icon: const Icon(
                Icons.call_end_rounded,
                color: Colors.white,
                size: 20,
              ),
              tooltip: 'Leave Live',
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveLobbySheet extends StatefulWidget {
  const _LiveLobbySheet({required this.store});

  final CalyxStore store;

  @override
  State<_LiveLobbySheet> createState() => _LiveLobbySheetState();
}

class _LiveLobbySheetState extends State<_LiveLobbySheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  String _mode = 'voice';
  String _layout = 'nine_seat';
  bool _creating = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _startNewRoom() async {
    if (_creating) return;
    setState(() => _creating = true);
    final UserAccount? cu = widget.store.currentUser;
    final String myName = (cu != null && cu.liveDisplayName.isNotEmpty)
        ? cu.liveDisplayName
        : (cu?.name ?? 'Calyx');
    final String title = _titleCtrl.text.trim().isEmpty
        ? '$myName Live Room'
        : _titleCtrl.text.trim();
    final LiveRoom? room = await widget.store.createAndEnterLiveRoom(
      title: title,
      mode: _mode,
      layout: _layout,
    );
    if (!mounted) return;
    setState(() => _creating = false);
    if (room != null) {
      Navigator.of(context).pop();
      openActiveLiveRoom(context, widget.store);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final List<LiveRoom> rooms = widget.store.liveRooms;
        final LiveRoom? active = widget.store.activeLiveRoom;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: c.cardBorder),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                18,
                14,
                18,
                18 + MediaQuery.of(context).viewInsets.bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.cardBorder,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: c.accentSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.podcasts_rounded,
                          color: c.accent,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Calyx Live Lounge',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Voice, Video, 9-Seat Grid, Big Screen & PK Battles',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: widget.store.refreshLiveRooms,
                        icon: Icon(Icons.refresh_rounded, color: c.accent),
                        tooltip: 'Refresh Rooms',
                      ),
                    ],
                  ),
                  if (active != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.accentSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: c.accent.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Currently Live: ${active.title}',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${active.participantCount} in room',
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                              openActiveLiveRoom(context, widget.store);
                            },
                            child: const Text('Return'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'Start a New Live Room',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      hintText:
                          'Room title (e.g. Evening Hangout, Quran, Tech)...',
                      prefixIcon: Icon(Icons.edit_rounded),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Voice Room'),
                          avatar: const Icon(Icons.mic_rounded, size: 16),
                          selected: _mode == 'voice',
                          onSelected: (_) => setState(() => _mode = 'voice'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ChoiceChip(
                          label: const Text('Video Room'),
                          avatar: const Icon(Icons.videocam_rounded, size: 16),
                          selected: _mode == 'video',
                          onSelected: (_) => setState(() => _mode = 'video'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('Solo Live'),
                        selected: _layout == 'stage',
                        onSelected: (_) => setState(() => _layout = 'stage'),
                      ),
                      ChoiceChip(
                        label: const Text('9-Seat Grid'),
                        selected: _layout == 'nine_seat',
                        onSelected: (_) =>
                            setState(() => _layout = 'nine_seat'),
                      ),
                      ChoiceChip(
                        label: const Text('Big Screen'),
                        selected: _layout == 'big_screen',
                        onSelected: (_) =>
                            setState(() => _layout = 'big_screen'),
                      ),
                      ChoiceChip(
                        label: const Text('PK Match'),
                        selected: _layout == 'pk',
                        onSelected: (_) => setState(() => _layout = 'pk'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _creating ? null : _startNewRoom,
                      icon: const Icon(Icons.sensors_rounded),
                      label: Text(
                        _creating ? 'Starting Live...' : 'Go Live Now',
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Active Live Rooms (${rooms.length})',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (rooms.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: c.canvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Text(
                        'No active Live rooms right now. Tap "Go Live Now" above to start the first room!',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12.5,
                        ),
                      ),
                    )
                  else
                    ...rooms.map((LiveRoom room) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.canvas,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Row(
                          children: <Widget>[
                            CircleAvatar(
                              backgroundColor: c.accentSoft,
                              child: Icon(
                                room.mode == 'video'
                                    ? Icons.videocam_rounded
                                    : Icons.mic_rounded,
                                color: c.accent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    room.title,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    'Host: ${room.hostName} · ${room.participantCount} live · ${room.layout.replaceAll('_', ' ').toUpperCase()}',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () async {
                                final LiveRoom? joined = await widget.store
                                    .joinLiveRoomById(room.id);
                                if (!context.mounted) return;
                                if (joined != null) {
                                  Navigator.of(context).pop();
                                  openActiveLiveRoom(context, widget.store);
                                }
                              },
                              child: const Text('Join'),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class LiveRoomScreen extends StatefulWidget {
  const LiveRoomScreen({super.key, required this.store});

  final CalyxStore store;

  @override
  State<LiveRoomScreen> createState() => _LiveRoomScreenState();
}

class _LikeParticle {
  const _LikeParticle({
    required this.id,
    required this.emoji,
    required this.start,
    required this.end,
    required this.size,
    required this.durationMs,
  });

  final int id;
  final String emoji;
  final Offset start;
  final Offset end;
  final double size;
  final int durationMs;
}

class _LiveRoomScreenState extends State<LiveRoomScreen> {
  final TextEditingController _chatCtrl = TextEditingController();
  final math.Random _rng = math.Random();
  Timer? _pkTimer;
  Timer? _bannerTimer;
  Timer? _tapLikeTimer;
  Timer? _burstTimer;
  Timer? _goalCycleTimer;
  Timer? _milestoneTimer;
  int _pkRemainingSec = 180;
  String? _lastGiftId;
  int _tapLikeCombo = 0;
  bool _showTapLikeBar = false;
  int _goalCycleIdx = 0;
  final Map<String, int> _lastGoalMilestone = <String, int>{};
  String? _goalMilestoneBanner;
  final List<_LikeParticle> _particles = <_LikeParticle>[];
  int _nextParticleId = 1;
  int _comboTapsForBurst = 0;
  String? _stageBgImageUrl;
  String? _stageBgPreset;
  String? _livePollQuestion;
  List<String> _livePollOptions = <String>[];
  List<int> _livePollVotes = <int>[];
  int _luckyBoxCoins = 0;
  bool _teamPkMode = false;
  int _pkWinStreak = 0;
  String? _pinnedLinkTitle;
  String? _pinnedLinkUrl;
  bool _replaySaved = false;
  final Set<String> _followedUserIds = <String>{};
  final Map<int, String> _seatBoxImages = <int, String>{};

  static const List<String> _likeEmojis = <String>[
    '❤️',
    '💖',
    '🌸',
    '🌺',
    '🌷',
    '💐',
    '💚',
    '✨',
  ];

  @override
  void initState() {
    super.initState();
    _pkTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final LiveRoom? room = widget.store.activeLiveRoom;
      if (room == null || !room.pk.active) return;
      final int now = DateTime.now().millisecondsSinceEpoch;
      final int rem = ((room.pk.endsAtMs - now) / 1000).ceil().clamp(0, 3600);
      if (mounted && rem != _pkRemainingSec) {
        setState(() => _pkRemainingSec = rem);
      }
    });
    _goalCycleTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      final LiveRoom? room = widget.store.activeLiveRoom;
      if (room != null && room.goals.length > 1 && mounted) {
        setState(() => _goalCycleIdx = (_goalCycleIdx + 1) % room.goals.length);
      }
    });
  }

  @override
  void dispose() {
    _pkTimer?.cancel();
    _bannerTimer?.cancel();
    _tapLikeTimer?.cancel();
    _burstTimer?.cancel();
    _goalCycleTimer?.cancel();
    _milestoneTimer?.cancel();
    _chatCtrl.dispose();
    super.dispose();
  }

  void _spawnParticle({
    required Offset start,
    required Offset end,
    required double size,
    required int durationMs,
  }) {
    final int pid = _nextParticleId++;
    final String emoji = _likeEmojis[_rng.nextInt(_likeEmojis.length)];
    final _LikeParticle p = _LikeParticle(
      id: pid,
      emoji: emoji,
      start: start,
      end: end,
      size: size,
      durationMs: durationMs,
    );
    _particles.add(p);
    if (_particles.length > 60) {
      _particles.removeAt(0);
    }
    Timer(Duration(milliseconds: durationMs + 60), () {
      if (mounted) {
        setState(() {
          _particles.removeWhere((_LikeParticle item) => item.id == pid);
        });
      }
    });
  }

  void _spawnFullScreenBurst() {
    if (!mounted) return;
    final Size sz = MediaQuery.of(context).size;
    setState(() {
      for (int i = 0; i < 22; i++) {
        final double startX = sz.width * (0.1 + _rng.nextDouble() * 0.8);
        final double startY = sz.height * (0.25 + _rng.nextDouble() * 0.55);
        final double endX = sz.width * (0.05 + _rng.nextDouble() * 0.9);
        final double endY = sz.height * (0.05 + _rng.nextDouble() * 0.85);
        _spawnParticle(
          start: Offset(startX, startY),
          end: Offset(endX, endY),
          size: 20 + _rng.nextDouble() * 14,
          durationMs: 1200 + _rng.nextInt(600),
        );
      }
    });
  }

  void _onTapLikeAt(Offset globalPos) {
    widget.store.likeActiveLiveRoom();
    final Size sz = MediaQuery.of(context).size;
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final Offset localStart = box != null
        ? box.globalToLocal(globalPos)
        : globalPos;
    setState(() {
      _tapLikeCombo = _tapLikeCombo >= 20 ? 20 : _tapLikeCombo + 1;
      _showTapLikeBar = true;
      _comboTapsForBurst++;
      // Spawn 2-3 flowers/hearts traveling upward toward Host box (top-left/center)
      for (int i = 0; i < 2; i++) {
        final double jitterX = (_rng.nextDouble() - 0.5) * 44;
        final double targetX = sz.width * 0.24 + (_rng.nextDouble() - 0.5) * 50;
        final double targetY = 64 + _rng.nextDouble() * 48;
        _spawnParticle(
          start: Offset(localStart.dx + jitterX, localStart.dy),
          end: Offset(targetX, targetY),
          size: 20 + _rng.nextDouble() * 8,
          durationMs: 800 + _rng.nextInt(300),
        );
      }
    });
    _tapLikeTimer?.cancel();
    _tapLikeTimer = Timer(const Duration(milliseconds: 2400), () {
      if (mounted) {
        setState(() {
          _showTapLikeBar = false;
          _tapLikeCombo = 0;
        });
      }
    });
    _burstTimer?.cancel();
    _burstTimer = Timer(const Duration(milliseconds: 1100), () {
      if (mounted && _comboTapsForBurst >= 2) {
        _spawnFullScreenBurst();
      }
      _comboTapsForBurst = 0;
    });
  }

  void _onTapLike() {
    final Size sz = MediaQuery.of(context).size;
    _onTapLikeAt(Offset(sz.width * 0.5, sz.height * 0.55));
  }

  void _checkGoalMilestones(LiveRoom room) {
    for (final LiveGoalItem g in room.goals) {
      final int pct = g.percent;
      int milestone = 0;
      if (pct >= 100) {
        milestone = 100;
      } else if (pct >= 75) {
        milestone = 75;
      } else if (pct >= 50) {
        milestone = 50;
      } else if (pct >= 25) {
        milestone = 25;
      }
      final int prev = _lastGoalMilestone[g.giftName] ?? 0;
      if (milestone > prev) {
        _lastGoalMilestone[g.giftName] = milestone;
        final String msg = milestone == 100
            ? '🎉 ${g.emoji} ${g.giftName} Goal 100% Completed!'
            : '🎯 ${g.emoji} ${g.giftName} Goal $milestone% Reached!';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() => _goalMilestoneBanner = msg);
          _milestoneTimer?.cancel();
          _milestoneTimer = Timer(const Duration(seconds: 3), () {
            if (mounted) setState(() => _goalMilestoneBanner = null);
          });
        });
      }
    }
  }

  static const List<Map<String, dynamic>> _kGiftCatalog =
      <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Heart Me',
          'emoji': '❤️‍🔥',
          'points': 1,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Pink Rose',
          'emoji': '🌷',
          'points': 1,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Panda',
          'emoji': '🐼',
          'points': 5,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Red Roses',
          'emoji': '🌹',
          'points': 5,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Rosa',
          'emoji': '🌺',
          'points': 10,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Guldasta',
          'emoji': '💐',
          'points': 10,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Perfume',
          'emoji': '🧴',
          'points': 20,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Doughnut',
          'emoji': '🍩',
          'points': 30,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'I Love You',
          'emoji': '❤️',
          'points': 49,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Calyx Lotus',
          'emoji': '🪷',
          'points': 50,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Hand Heart',
          'emoji': '🫶',
          'points': 100,
          'fx': 'floral',
        },
        <String, dynamic>{
          'name': 'Confetti',
          'emoji': '🎉',
          'points': 100,
          'fx': 'rain',
        },
        <String, dynamic>{
          'name': 'Crown',
          'emoji': '👑',
          'points': 100,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Sunglasses',
          'emoji': '🕶️',
          'points': 199,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Corgi',
          'emoji': '🐕',
          'points': 299,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Money Gun',
          'emoji': '🔫',
          'points': 500,
          'fx': 'rain',
        },
        <String, dynamic>{
          'name': 'Money Rain',
          'emoji': '💸',
          'points': 500,
          'fx': 'rain',
        },
        <String, dynamic>{
          'name': 'Swan',
          'emoji': '🦢',
          'points': 699,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Galaxy',
          'emoji': '🌌',
          'points': 1000,
          'fx': 'cosmos',
        },
        <String, dynamic>{
          'name': 'Disco Ball',
          'emoji': '🪩',
          'points': 1000,
          'fx': 'cosmos',
        },
        <String, dynamic>{
          'name': 'Whale Diving',
          'emoji': '🐋',
          'points': 2150,
          'fx': 'ocean',
        },
        <String, dynamic>{
          'name': 'Mermaid',
          'emoji': '🧜‍♀️',
          'points': 2988,
          'fx': 'ocean',
        },
        <String, dynamic>{
          'name': 'Meteor Shower',
          'emoji': '☄️',
          'points': 3000,
          'fx': 'rain',
        },
        <String, dynamic>{
          'name': 'Leon the Kitten',
          'emoji': '🐱',
          'points': 4888,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Flying Jets',
          'emoji': '🛩️',
          'points': 5000,
          'fx': 'jet',
        },
        <String, dynamic>{
          'name': 'Airplane',
          'emoji': '✈️',
          'points': 6000,
          'fx': 'jet',
        },
        <String, dynamic>{
          'name': 'Sports Car',
          'emoji': '🏎️',
          'points': 7000,
          'fx': 'car',
        },
        <String, dynamic>{
          'name': 'Interstellar',
          'emoji': '🚀',
          'points': 10000,
          'fx': 'car',
        },
        <String, dynamic>{
          'name': 'Planet',
          'emoji': '🪐',
          'points': 15000,
          'fx': 'cosmos',
        },
        <String, dynamic>{
          'name': 'Rosa Nebula',
          'emoji': '🌺',
          'points': 15000,
          'fx': 'cosmos',
        },
        <String, dynamic>{
          'name': 'Diamond Flight',
          'emoji': '💎',
          'points': 18000,
          'fx': 'jet',
        },
        <String, dynamic>{
          'name': 'Lion',
          'emoji': '🦁',
          'points': 29999,
          'fx': 'animal',
        },
        <String, dynamic>{
          'name': 'Calyx Universe',
          'emoji': '✨',
          'points': 44999,
          'fx': 'cosmos',
        },
      ];

  void _scheduleClearGift(LiveGiftEvent gift) {
    if (_lastGiftId == gift.id) return;
    _lastGiftId = gift.id;
    _bannerTimer?.cancel();
    final int ms = gift.points >= 5000
        ? 4000
        : (gift.points >= 500 ? 3300 : 2500);
    _bannerTimer = Timer(Duration(milliseconds: ms), () {
      if (mounted) widget.store.clearLiveGiftBanner();
    });
  }

  String _formatPkTime(int sec) {
    final String m = (sec ~/ 60).toString().padLeft(2, '0');
    final String s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _formatCoins(int n) {
    final String s = n.toString();
    if (s.length <= 3) return s;
    final StringBuffer buf = StringBuffer();
    int count = 0;
    for (int i = s.length - 1; i >= 0; i--) {
      buf.write(s[i]);
      count++;
      if (count % 3 == 0 && i != 0) buf.write(',');
    }
    return buf.toString().split('').reversed.join();
  }

  void _showShareLiveSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final String link = 'https://calyxchat-app.cloud.run/?live=${room.id}';
    String query = '';
    final Set<String> sentIds = <String>{};
    final Set<String> sendingIds = <String>{};

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(void Function()) setLocal) {
            final List<Contact> friends = widget.store.contacts
                .where((Contact ct) => !ct.isGroup)
                .where((Contact ct) {
                  if (query.trim().isEmpty) return true;
                  final String q = query.trim().toLowerCase();
                  return ct.name.toLowerCase().contains(q) ||
                      ct.handle.toLowerCase().contains(q);
                })
                .toList()
              ..sort((Contact a, Contact b) {
                if (a.isOnline != b.isOnline) {
                  return a.isOnline ? -1 : 1;
                }
                return a.name.toLowerCase().compareTo(b.name.toLowerCase());
              });

            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.74,
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    14 + MediaQuery.of(ctx).viewInsets.bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: c.cardBorder,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          Icon(Icons.share_rounded, color: c.accent, size: 22),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Share Live',
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  room.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: c.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        onChanged: (String v) => setLocal(() => query = v),
                        style: TextStyle(color: c.textPrimary, fontSize: 13.5),
                        decoration: InputDecoration(
                          hintText: 'Search friends or contacts...',
                          hintStyle: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                          ),
                          prefixIcon: Icon(
                            Icons.search_rounded,
                            color: c.textSecondary,
                            size: 20,
                          ),
                          filled: true,
                          fillColor: c.surfaceElevated,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: c.cardBorder),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(color: c.cardBorder),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Flexible(
                        child: friends.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 28,
                                ),
                                child: Center(
                                  child: Text(
                                    query.trim().isEmpty
                                        ? 'No friends or contacts found yet.'
                                        : 'No matching friends found.',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                shrinkWrap: true,
                                itemCount: friends.length,
                                separatorBuilder: (_, __) => Divider(
                                  height: 1,
                                  color: c.cardBorder.withValues(alpha: 0.4),
                                ),
                                itemBuilder: (BuildContext _, int idx) {
                                  final Contact ct = friends[idx];
                                  final bool isSent = sentIds.contains(ct.id);
                                  final bool isSending =
                                      sendingIds.contains(ct.id);
                                  return ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 2,
                                    ),
                                    leading: CalyxAvatar(
                                      contact: ct,
                                      radius: 22,
                                      showOnlineDot: true,
                                    ),
                                    title: Text(
                                      ct.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    subtitle: Text(
                                      ct.isOnline
                                          ? 'Online · ${ct.handle}'
                                          : ct.handle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: ct.isOnline
                                            ? Colors.greenAccent
                                            : c.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    trailing: FilledButton(
                                      onPressed: (isSent || isSending)
                                          ? null
                                          : () async {
                                              setLocal(
                                                () => sendingIds.add(ct.id),
                                              );
                                              final bool ok = await widget.store
                                                  .sendLiveInviteToContact(
                                                    ct.id,
                                                    roomId: room.id,
                                                    roomTitle: room.title,
                                                    hostName: room.hostName,
                                                  );
                                              if (!ctx.mounted) return;
                                              setLocal(() {
                                                sendingIds.remove(ct.id);
                                                if (ok) sentIds.add(ct.id);
                                              });
                                            },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: isSent
                                            ? Colors.green.withValues(
                                                alpha: 0.2,
                                              )
                                            : c.accent,
                                        foregroundColor: isSent
                                            ? Colors.greenAccent
                                            : Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 14,
                                          vertical: 8,
                                        ),
                                        minimumSize: const Size(74, 34),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                      ),
                                      child: Text(
                                        isSending
                                            ? '...'
                                            : (isSent ? 'Sent ✓' : 'Send'),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: link));
                                Navigator.of(ctx).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Live invite link copied: $link',
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.link_rounded, size: 18),
                              label: const Text('Copy Link'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.textPrimary,
                                side: BorderSide(color: c.cardBorder),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showGiftSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final String myId = widget.store.currentUser?.id ?? '';
    String selectedSide = 'left';
    String tierFilter = 'all';

    // Build recipient list: Host + any occupied Guest seats (excluding self)
    final List<Map<String, String>> recipients = <Map<String, String>>[
      <String, String>{
        'id': room.hostId,
        'name': '${room.hostName} (Host)',
        'rawName': room.hostName,
      },
    ];
    for (final LiveSeat s in room.seats) {
      final UserAccount? u = s.user;
      if (u != null && u.id != room.hostId && u.id != myId) {
        recipients.add(<String, String>{
          'id': u.id,
          'name': '${u.name} (Seat ${s.index + 1})',
          'rawName': u.name,
        });
      }
    }
    String selectedRecipientId = recipients.first['id']!;
    String selectedRecipientName = recipients.first['rawName']!;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, void Function(void Function()) setLocal) {
            final List<Map<String, dynamic>> filtered = _kGiftCatalog.where((
              g,
            ) {
              final int pts = g['points'] as int;
              if (tierFilter == 'small') return pts < 100;
              if (tierFilter == 'mid') return pts >= 100 && pts < 1000;
              if (tierFilter == 'luxury') return pts >= 1000;
              return true;
            }).toList();

            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.68,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Gifts Gallery',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          ActionChip(
                            avatar: const Text('🪙'),
                            label: Text(
                              '${_formatCoins(widget.store.currentCoins)} · Top Up',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              showWalletSheet(context, widget.store);
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Recipient selector (Host or Guest)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            Text(
                              'To: ',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            ...recipients.map((Map<String, String> r) {
                              final bool sel = r['id'] == selectedRecipientId;
                              return Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    r['name']!,
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: sel,
                                  onSelected: (_) => setLocal(() {
                                    selectedRecipientId = r['id']!;
                                    selectedRecipientName = r['rawName']!;
                                  }),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                      if (room.pk.active) ...<Widget>[
                        const SizedBox(height: 6),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: ChoiceChip(
                                label: Text('Team ${room.pk.leftName}'),
                                selected: selectedSide == 'left',
                                onSelected: (_) =>
                                    setLocal(() => selectedSide = 'left'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ChoiceChip(
                                label: Text('Team ${room.pk.rightName}'),
                                selected: selectedSide == 'right',
                                onSelected: (_) =>
                                    setLocal(() => selectedSide = 'right'),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 8),
                      // Coin tier filter
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <Widget>[
                            for (final List<String> tab in const <List<String>>[
                              <String>['all', 'All (${33})'],
                              <String>['small', '1–99 🪙'],
                              <String>['mid', '100–999 🪙'],
                              <String>['luxury', '1K–45K 🪙'],
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: ChoiceChip(
                                  label: Text(
                                    tab[1],
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                  selected: tierFilter == tab[0],
                                  onSelected: (_) =>
                                      setLocal(() => tierFilter = tab[0]),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: GridView.builder(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                childAspectRatio: 0.96,
                                mainAxisSpacing: 8,
                                crossAxisSpacing: 8,
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (BuildContext _, int i) {
                            final Map<String, dynamic> g = filtered[i];
                            final int pts = g['points'] as int;
                            final bool isLuxury = pts >= 1000;
                            return InkWell(
                              borderRadius: BorderRadius.circular(14),
                              onTap: () async {
                                final bool ok = await widget.store.sendLiveGift(
                                  giftName: g['name'] as String,
                                  emoji: g['emoji'] as String,
                                  points: pts,
                                  side: selectedSide,
                                  recipientId: selectedRecipientId,
                                  recipientName: selectedRecipientName,
                                );
                                if (!ctx.mounted) return;
                                Navigator.of(ctx).pop();
                                if (!ok && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Not enough Coins! Top up your wallet.',
                                      ),
                                    ),
                                  );
                                  showWalletSheet(context, widget.store);
                                }
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: c.canvas,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isLuxury
                                        ? const Color(0xFFFFD54F)
                                              .withValues(alpha: 0.7)
                                        : c.cardBorder,
                                    width: isLuxury ? 1.3 : 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Text(
                                      g['emoji'] as String,
                                      style: const TextStyle(fontSize: 28),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      g['name'] as String,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '🪙 ${_formatCoins(pts)}',
                                      style: TextStyle(
                                        color: isLuxury
                                            ? const Color(0xFFFFD54F)
                                            : c.accent,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showSoundboardSheet() {
    final CalyxColors c = context.calyx;
    const List<Map<String, String>> fx = <Map<String, String>>[
      <String, String>{'emoji': '👏', 'label': 'Applause'},
      <String, String>{'emoji': '😂', 'label': 'Laugh'},
      <String, String>{'emoji': '🎉', 'label': 'Cheer'},
      <String, String>{'emoji': '🔥', 'label': 'Fire'},
      <String, String>{'emoji': '❤️', 'label': 'Love'},
      <String, String>{'emoji': '🥁', 'label': 'Drumroll'},
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Soundboard & Live Reactions',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: fx.map((Map<String, String> item) {
                  return ActionChip(
                    avatar: Text(item['emoji']!),
                    label: Text(item['label']!),
                    onPressed: () {
                      widget.store.sendLiveReaction(
                        emoji: item['emoji']!,
                        label: item['label']!,
                      );
                      Navigator.of(ctx).pop();
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showLiveSettingsSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final bool isVoiceRoom = room.mode == 'voice';
    const List<Map<String, String>> voiceLayoutOptions = <Map<String, String>>[
      <String, String>{'id': 'nine_seat', 'label': 'Fixed Grid'},
      <String, String>{'id': 'thirteen_round', 'label': '13-Seat Round'},
      <String, String>{'id': 'side_by_side', 'label': 'Side by Side'},
      <String, String>{'id': 'spotlight', 'label': 'Spot Grid'},
    ];
    const List<Map<String, String>> videoLayoutOptions = <Map<String, String>>[
      <String, String>{'id': 'stage', 'label': 'Full Screen'},
      <String, String>{'id': 'fluid_panel', 'label': 'Fluid Panel'},
      <String, String>{'id': 'fluid_grid', 'label': 'Fluid Grid'},
      <String, String>{'id': 'nine_seat', 'label': 'Fixed Grid'},
      <String, String>{'id': 'big_screen', 'label': 'Fixed Panel'},
      <String, String>{'id': 'side_by_side', 'label': 'Side by Side'},
      <String, String>{'id': 'spotlight', 'label': 'Spotlight'},
      <String, String>{'id': 'roundtable_1', 'label': 'Roundtable I'},
      <String, String>{'id': 'roundtable_2', 'label': 'Roundtable II'},
      <String, String>{'id': 'pk', 'label': 'PK Match'},
    ];
    final List<Map<String, String>> layoutOptions = isVoiceRoom
        ? voiceLayoutOptions
        : videoLayoutOptions;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Layout & Live Settings',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Layout',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isVoiceRoom ? 3 : 4,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 10,
                    childAspectRatio: isVoiceRoom ? 0.78 : 0.66,
                  ),
                  itemCount: layoutOptions.length,
                  itemBuilder: (BuildContext _, int i) {
                    final String id = layoutOptions[i]['id']!;
                    final String label = layoutOptions[i]['label']!;
                    final bool selected = room.layout == id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        widget.store.updateLiveMode(layout: id);
                        Navigator.of(ctx).pop();
                      },
                      child: Column(
                        children: <Widget>[
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: c.canvas,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected ? c.accent : c.cardBorder,
                                  width: selected ? 2.2 : 1,
                                ),
                              ),
                              child: CustomPaint(
                                painter: _LayoutThumbPainter(
                                  layoutId: id,
                                  fillColor: selected
                                      ? c.accent.withValues(alpha: 0.35)
                                      : c.textSecondary.withValues(alpha: 0.25),
                                  highlightColor: selected
                                      ? c.accent
                                      : c.textSecondary.withValues(alpha: 0.42),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: selected ? c.accent : c.textPrimary,
                              fontSize: 10.5,
                              fontWeight: selected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 14),
                Text(
                  'Room Mode',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Voice Room'),
                        avatar: const Icon(Icons.mic_rounded, size: 16),
                        selected: room.mode == 'voice',
                        onSelected: (_) {
                          widget.store.updateLiveMode(mode: 'voice');
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: const Text('Video Room'),
                        avatar: const Icon(Icons.videocam_rounded, size: 16),
                        selected: room.mode == 'video',
                        onSelected: (_) {
                          widget.store.updateLiveMode(mode: 'video');
                          Navigator.of(ctx).pop();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.flag_rounded,
                    color: Colors.pinkAccent,
                  ),
                  title: const Text('Set Live Goal (Gifts & Target)'),
                  subtitle: Text(
                    room.goals.isEmpty
                        ? 'Select gifts & target quantities'
                        : '${room.goals.length} gift goal(s) active',
                    style: const TextStyle(fontSize: 11.5),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showGoalSetupSheet(room);
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.admin_panel_settings_rounded,
                    color: c.accent,
                  ),
                  title: const Text('Host Controls (Requests, Drop & Block)'),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showHandQueueSheet(room);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showGoalSetupSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final Map<String, int> targets = <String, int>{};
    for (final LiveGoalItem g in room.goals) {
      targets[g.giftName] = g.target;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocal) {
            return SafeArea(
              child: SizedBox(
                height: MediaQuery.of(ctx).size.height * 0.68,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Set Live Goal (Gifts Gallery)',
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Select gifts & target quantities. Active goals rotate every 10 seconds above the boxes.',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _kGiftCatalog.length,
                          itemBuilder: (BuildContext _, int i) {
                            final Map<String, dynamic> item = _kGiftCatalog[i];
                            final String name = item['name'] as String;
                            final String emoji = item['emoji'] as String;
                            final int pts = item['points'] as int;
                            final int qty = targets[name] ?? 0;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Text(
                                emoji,
                                style: const TextStyle(fontSize: 26),
                              ),
                              title: Text(
                                '$name (🪙 ${_formatCoins(pts)})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: Text(
                                qty > 0 ? 'Target: $qty' : 'Not added',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline_rounded,
                                    ),
                                    onPressed: qty > 0
                                        ? () => setLocal(() {
                                            final int next = qty >= 10
                                                ? qty - 5
                                                : qty - 1;
                                            if (next <= 0) {
                                              targets.remove(name);
                                            } else {
                                              targets[name] = next;
                                            }
                                          })
                                        : null,
                                  ),
                                  Text(
                                    '$qty',
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      Icons.add_circle_outline_rounded,
                                      color: c.accent,
                                    ),
                                    onPressed: () => setLocal(() {
                                      targets[name] = qty == 0 ? 10 : qty + 10;
                                    }),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () {
                                widget.store.updateLiveMode(
                                  goals: <LiveGoalItem>[],
                                );
                                Navigator.of(ctx).pop();
                              },
                              child: const Text('Clear Goal'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: () {
                                final List<LiveGoalItem> nextGoals =
                                    <LiveGoalItem>[];
                                for (final Map<String, dynamic> item
                                    in _kGiftCatalog) {
                                  final String name = item['name'] as String;
                                  final int qty = targets[name] ?? 0;
                                  if (qty > 0) {
                                    final int existingCurrent = room.goals
                                        .where(
                                          (LiveGoalItem g) =>
                                              g.giftName == name,
                                        )
                                        .fold<int>(
                                          0,
                                          (_, LiveGoalItem g) => g.current,
                                        );
                                    nextGoals.add(
                                      LiveGoalItem(
                                        giftName: name,
                                        emoji: item['emoji'] as String,
                                        target: qty,
                                        current: existingCurrent,
                                      ),
                                    );
                                  }
                                }
                                widget.store.updateLiveMode(goals: nextGoals);
                                Navigator.of(ctx).pop();
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: c.accent,
                              ),
                              child: const Text('Save Live Goal'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showHandQueueSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final List<LiveSeat> activeGuests = room.seats
        .where((LiveSeat s) => s.user != null && s.user!.id != room.hostId)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Host Controls · Requests (${room.handRaised.length})',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (room.handRaised.isEmpty)
                  Text(
                    'No guest requests right now.',
                    style: TextStyle(color: c.textSecondary, fontSize: 13),
                  )
                else
                  ...room.handRaised.map((UserAccount u) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.accentSoft,
                        child: Text(
                          u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                          style: TextStyle(color: c.accent),
                        ),
                      ),
                      title: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              u.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (u.isVerified)
                            CalyxVerifiedBadge(tier: u.verifiedTier),
                        ],
                      ),
                      subtitle: Text('@${u.handle} · Wants to join guest seat'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          FilledButton(
                            onPressed: () {
                              widget.store.updateLiveHand(
                                action: 'approve',
                                targetUserId: u.id,
                              );
                              Navigator.of(ctx).pop();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: c.accent,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              minimumSize: const Size(0, 32),
                            ),
                            child: const Text(
                              'Accept',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: 'Decline',
                            icon: Icon(
                              Icons.cancel_rounded,
                              color: c.textSecondary,
                            ),
                            onPressed: () {
                              widget.store.updateLiveHand(
                                action: 'decline',
                                targetUserId: u.id,
                              );
                              Navigator.of(ctx).pop();
                            },
                          ),
                          IconButton(
                            tooltip: 'Block User',
                            icon: Icon(Icons.block_rounded, color: c.danger),
                            onPressed: () {
                              widget.store.updateLiveSeat(
                                seatIndex: -1,
                                action: 'block',
                                targetUserId: u.id,
                              );
                              Navigator.of(ctx).pop();
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                if (activeGuests.isNotEmpty) ...<Widget>[
                  const Divider(height: 22),
                  Text(
                    'On Guest Seats (${activeGuests.length})',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...activeGuests.map((LiveSeat s) {
                    final UserAccount u = s.user!;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.accentSoft,
                        child: Text(
                          u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                          style: TextStyle(color: c.accent),
                        ),
                      ),
                      title: Text('${u.name} (Seat ${s.index + 1})'),
                      subtitle: Text(s.muted ? 'Muted' : 'Speaking'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            tooltip: s.muted ? 'Unmute' : 'Mute',
                            icon: Icon(
                              s.muted
                                  ? Icons.mic_off_rounded
                                  : Icons.mic_rounded,
                              color: s.muted ? c.danger : c.accent,
                            ),
                            onPressed: () {
                              widget.store.updateLiveSeat(
                                seatIndex: s.index,
                                action: s.muted ? 'unmute' : 'mute',
                              );
                              Navigator.of(ctx).pop();
                            },
                          ),
                          IconButton(
                            tooltip: 'Drop from Guest',
                            icon: Icon(
                              Icons.person_remove_rounded,
                              color: Colors.orange,
                            ),
                            onPressed: () {
                              widget.store.updateLiveSeat(
                                seatIndex: s.index,
                                action: 'kick',
                                targetUserId: u.id,
                              );
                              Navigator.of(ctx).pop();
                            },
                          ),
                          IconButton(
                            tooltip: 'Block from Live',
                            icon: Icon(Icons.block_rounded, color: c.danger),
                            onPressed: () {
                              widget.store.updateLiveSeat(
                                seatIndex: -1,
                                action: 'block',
                                targetUserId: u.id,
                              );
                              Navigator.of(ctx).pop();
                            },
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (room.blockedUsers.isNotEmpty) ...<Widget>[
                  const Divider(height: 22),
                  Text(
                    'Blocked Users (${room.blockedUsers.length})',
                    style: TextStyle(
                      color: c.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...room.blockedUsers.map((UserAccount u) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.danger.withValues(alpha: 0.15),
                        child: Icon(
                          Icons.block_rounded,
                          color: c.danger,
                          size: 18,
                        ),
                      ),
                      title: Text(u.name),
                      subtitle: Text('@${u.handle}'),
                      trailing: TextButton(
                        onPressed: () {
                          widget.store.updateLiveSeat(
                            seatIndex: -1,
                            action: 'unblock',
                            targetUserId: u.id,
                          );
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Unblock'),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  void _showUserProfileSheet(UserAccount user, LiveRoom room) {
    final CalyxColors c = context.calyx;
    final String myId = widget.store.currentUser?.id ?? '';
    final bool isSelf = user.id == myId;
    final String dp = user.liveAvatarUrl.isNotEmpty
        ? user.liveAvatarUrl
        : user.avatarUrl;
    final String displayName = user.liveDisplayName.isNotEmpty
        ? user.liveDisplayName
        : user.name;
    final String handle = user.liveUsername.isNotEmpty
        ? user.liveUsername
        : user.handle;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext _, void Function(void Function()) setLocal) {
            final bool isFollowing = _followedUserIds.contains(user.id);
            final int followers =
                user.followersCount + (isFollowing ? 1 : 0);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        CircleAvatar(
                          radius: 34,
                          backgroundColor: c.accentSoft,
                          backgroundImage:
                              dp.isNotEmpty ? NetworkImage(dp) : null,
                          child: dp.isEmpty
                              ? Text(
                                  displayName.isNotEmpty
                                      ? displayName[0].toUpperCase()
                                      : '?',
                                  style: TextStyle(
                                    color: c.accent,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : null,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        fontSize: 19,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  if (user.liveRegion.isNotEmpty) ...<Widget>[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECFDF5),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        user.liveRegion,
                                        style: const TextStyle(
                                          color: Color(0xFF047857),
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                handle,
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.flag_outlined,
                            color: Colors.black54,
                          ),
                          onPressed: () {
                            Navigator.of(ctx).pop();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Profile reported for review.'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      '$followers followers · ${user.friendsCount} following',
                      style: const TextStyle(
                        color: Colors.black87,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if ((user.liveBio.isNotEmpty
                            ? user.liveBio
                            : user.bio)
                        .isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        user.liveBio.isNotEmpty ? user.liveBio : user.bio,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 13,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF7ED),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: <Widget>[
                                const Text('💎', style: TextStyle(fontSize: 18)),
                                const SizedBox(height: 4),
                                Text(
                                  'Coins ${user.coins}',
                                  style: const TextStyle(
                                    color: Color(0xFFC2410C),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFF1F2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: <Widget>[
                                const Text('❤️', style: TextStyle(fontSize: 18)),
                                const SizedBox(height: 4),
                                Text(
                                  'Community ${room.participantCount}',
                                  style: const TextStyle(
                                    color: Color(0xFFBE123C),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEEF2FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: <Widget>[
                                const Text('🔷', style: TextStyle(fontSize: 18)),
                                const SizedBox(height: 4),
                                Text(
                                  'Lv.${user.level}',
                                  style: const TextStyle(
                                    color: Color(0xFF4338CA),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7ED),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Text('🎁', style: TextStyle(fontSize: 18)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Gift Gallery · ${room.coinsEarned} coins',
                                  style: const TextStyle(
                                    color: Colors.black87,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                LinearProgressIndicator(
                                  value: (room.coinsEarned / 1000.0).clamp(
                                    0.05,
                                    1.0,
                                  ),
                                  backgroundColor: Colors.black12,
                                  color: const Color(0xFFEA580C),
                                  minHeight: 4,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isSelf) ...<Widget>[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton(
                          onPressed: () {
                            setState(() {
                              if (isFollowing) {
                                _followedUserIds.remove(user.id);
                              } else {
                                _followedUserIds.add(user.id);
                              }
                            });
                            setLocal(() {});
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: isFollowing
                                ? Colors.grey.shade200
                                : const Color(0xFFFE2C55),
                            foregroundColor: isFollowing
                                ? Colors.black87
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: Text(
                            isFollowing ? 'Following ✓' : '+ Follow',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _onSeatTap(LiveRoom room, LiveSeat seat, bool isHost, String myId) {
    if (seat.user == null) {
      if (seat.locked) {
        if (isHost) {
          widget.store.updateLiveSeat(seatIndex: seat.index, action: 'unlock');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This guest seat is locked by the host.'),
            ),
          );
        }
        return;
      }
      if (isHost) {
        _showHandQueueSheet(room);
      } else {
        final bool alreadyRequested = room.handRaised.any(
          (UserAccount u) => u.id == myId,
        );
        if (alreadyRequested) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Guest request already sent. Waiting for host to accept.',
              ),
            ),
          );
        } else {
          widget.store.updateLiveHand(action: 'raise');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Guest seat request sent to host!')),
          );
        }
      }
      return;
    }

    final bool isMe = seat.user!.id == myId;
    if (!isHost && !isMe) {
      _showUserProfileSheet(seat.user!, room);
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.calyx.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                title: Text(
                  'Seat ${seat.index + 1} · ${seat.user!.name}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (isHost && room.layout == 'big_screen')
                ListTile(
                  leading: const Icon(Icons.featured_video_rounded),
                  title: const Text('Move to Big Screen'),
                  onTap: () {
                    widget.store.updateLiveMode(bigScreenUserId: seat.user!.id);
                    Navigator.of(ctx).pop();
                  },
                ),
              ListTile(
                leading: Icon(
                  seat.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                  color: seat.muted ? context.calyx.danger : null,
                ),
                title: Text(
                  isHost && !isMe
                      ? (seat.muted ? 'Allow Guest Mic' : 'Close Guest Mic')
                      : (seat.hostMuted
                            ? 'Mic Closed by Host'
                            : (seat.muted ? 'Unmute Mic' : 'Mute Mic')),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  if (!isHost && isMe && seat.hostMuted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Host has closed your mic for this live.',
                        ),
                      ),
                    );
                    return;
                  }
                  widget.store.updateLiveSeat(
                    seatIndex: seat.index,
                    action: seat.muted ? 'unmute' : 'mute',
                  );
                },
              ),
              if (isMe)
                ListTile(
                  leading: Icon(
                    seat.videoOn
                        ? Icons.videocam_off_rounded
                        : Icons.videocam_rounded,
                  ),
                  title: Text(
                    seat.videoOn ? 'Turn Camera Off' : 'Turn Camera On',
                  ),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: seat.index,
                      action: 'video',
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              if (isHost && !isMe)
                ListTile(
                  leading: Icon(
                    seat.videoOn
                        ? Icons.videocam_off_rounded
                        : Icons.videocam_rounded,
                    color: seat.videoOn
                        ? context.calyx.danger
                        : context.calyx.accent,
                  ),
                  title: Text(
                    seat.videoOn
                        ? 'Turn Guest Camera OFF'
                        : 'Ask Guest to Turn Camera ON',
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (seat.videoOn) {
                      widget.store.updateLiveSeat(
                        seatIndex: seat.index,
                        action: 'video_off',
                      );
                    } else {
                      widget.store.updateLiveSeat(
                        seatIndex: seat.index,
                        action: 'request_camera',
                        targetUserId: seat.user!.id,
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Camera ON request sent to ${seat.user!.name}!',
                          ),
                        ),
                      );
                    }
                  },
                ),
              if (isMe)
                ListTile(
                  leading: const Icon(Icons.exit_to_app_rounded),
                  title: const Text('Step Down to Listeners'),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: seat.index,
                      action: 'leave',
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              if (isHost && !isMe)
                ListTile(
                  leading: const Icon(
                    Icons.person_remove_rounded,
                    color: Colors.orange,
                  ),
                  title: const Text('Drop from Guest Seat'),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: seat.index,
                      action: 'kick',
                      targetUserId: seat.user!.id,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              if (isHost && !isMe)
                ListTile(
                  leading: Icon(
                    Icons.block_rounded,
                    color: context.calyx.danger,
                  ),
                  title: Text(
                    'Block from Live Room',
                    style: TextStyle(color: context.calyx.danger),
                  ),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: -1,
                      action: 'block',
                      targetUserId: seat.user!.id,
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              if (isHost && !isMe)
                ListTile(
                  leading: const Icon(Icons.lock_rounded),
                  title: const Text('Lock Seat'),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: seat.index,
                      action: 'lock',
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return AnimatedBuilder(
      animation: widget.store,
      builder: (BuildContext context, _) {
        final LiveRoom? room = widget.store.activeLiveRoom;
        if (room == null) {
          final String? blockedMsg = widget.store.consumeLiveBlockedMessage();
          return Scaffold(
            backgroundColor: c.canvas,
            appBar: AppBar(title: const Text('Calyx Live')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (blockedMsg != null) ...<Widget>[
                      Icon(Icons.block_rounded, color: c.danger, size: 48),
                      const SizedBox(height: 12),
                      Text(
                        blockedMsg,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Live Ended · Back to CalyxChat'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final String myId = widget.store.currentUser?.id ?? '';
        final bool isHost = room.hostId == myId;
        LiveSeat? mySeat;
        for (final LiveSeat s in room.seats) {
          if (s.user?.id == myId) {
            mySeat = s;
            break;
          }
        }
        final bool amHandRaised = room.handRaised.any((u) => u.id == myId);
        final LiveGiftEvent? giftBanner = widget.store.lastLiveGift;
        if (giftBanner != null) _scheduleClearGift(giftBanner);
        _checkGoalMilestones(room);
        final String? camReqHost = widget.store
            .consumePendingCameraRequestHost();
        if (camReqHost != null && mySeat != null && !mySeat.videoOn) {
          final int targetSeatIndex = mySeat.index;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            showDialog<void>(
              context: context,
              builder: (BuildContext dCtx) {
                return AlertDialog(
                  backgroundColor: c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  title: Row(
                    children: <Widget>[
                      Icon(Icons.videocam_rounded, color: c.accent),
                      const SizedBox(width: 8),
                      const Text('Camera Request'),
                    ],
                  ),
                  content: Text(
                    '$camReqHost is asking you to turn your Camera ON.',
                  ),
                  actions: <Widget>[
                    TextButton(
                      onPressed: () => Navigator.of(dCtx).pop(),
                      child: const Text('Keep Off'),
                    ),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(dCtx).pop();
                        widget.store.updateLiveSeat(
                          seatIndex: targetSeatIndex,
                          action: 'video',
                        );
                      },
                      style: FilledButton.styleFrom(backgroundColor: c.accent),
                      child: const Text('Turn Camera ON'),
                    ),
                  ],
                );
              },
            );
          });
        }

        return Scaffold(
          backgroundColor: c.canvas,
          body: Container(
            decoration: BoxDecoration(
              image: _stageBgImageUrl != null
                  ? DecorationImage(
                      image: NetworkImage(_stageBgImageUrl!),
                      fit: BoxFit.cover,
                      colorFilter: ColorFilter.mode(
                        Colors.black.withValues(alpha: 0.35),
                        BlendMode.darken,
                      ),
                    )
                  : null,
              gradient: _stageBgImageUrl != null
                  ? null
                  : LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: _stageBgPreset == 'sunset'
                          ? const <Color>[
                              Color(0xFF4C1D95),
                              Color(0xFF9D174D),
                              Color(0xFFEA580C),
                            ]
                          : (_stageBgPreset == 'neon'
                                ? const <Color>[
                                    Color(0xFF0F172A),
                                    Color(0xFF312E81),
                                    Color(0xFF065F46),
                                  ]
                                : (_stageBgPreset == 'galaxy'
                                      ? const <Color>[
                                          Color(0xFF020617),
                                          Color(0xFF1E1B4B),
                                          Color(0xFF0F172A),
                                        ]
                                      : <Color>[
                                          c.surfaceElevated.withValues(
                                            alpha: 0.92,
                                          ),
                                          c.canvas,
                                          c.surface,
                                        ])),
                    ),
            ),
            child: Builder(
              builder: (BuildContext _) {
                const bool isFullScreenImmersive = true;
                final bool isEdgeToEdgeStage =
                    (room.layout == 'stage' &&
                        room.seats
                                .where((LiveSeat s) => s.user != null)
                                .length <=
                            1) ||
                    room.layout == 'big_screen' ||
                    room.layout == 'fluid_panel' ||
                    room.layout == 'fluid_grid' ||
                    room.layout == 'roundtable_1' ||
                    room.layout == 'roundtable_2';
                return Stack(
                  children: <Widget>[
                    if (isFullScreenImmersive && isEdgeToEdgeStage)
                      Positioned.fill(
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTapDown: (TapDownDetails d) =>
                              _onTapLikeAt(d.globalPosition),
                          child: _buildStageArea(room, isHost, myId, c),
                        ),
                      ),
                    SafeArea(
                      child: Column(
                        children: <Widget>[
                          // Top Header
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                            child: Row(
                              children: <Widget>[
                                Builder(
                                  builder: (BuildContext _) {
                                    UserAccount? hostAcc;
                                    for (final LiveSeat s in room.seats) {
                                      if (s.user?.id == room.hostId) {
                                        hostAcc = s.user;
                                        break;
                                      }
                                    }
                                    hostAcc ??= isHost
                                        ? widget.store.currentUser
                                        : null;
                                    final String hostDp =
                                        hostAcc != null &&
                                            hostAcc.liveAvatarUrl.isNotEmpty
                                        ? hostAcc.liveAvatarUrl
                                        : (hostAcc?.avatarUrl ?? '');
                                    return GestureDetector(
                                      onTap: () {
                                        final UserAccount target =
                                            hostAcc ??
                                            UserAccount(
                                              id: room.hostId,
                                              name: room.hostName,
                                              phone: '',
                                              email: '',
                                              handle:
                                                  '@${room.hostName.toLowerCase().replaceAll(' ', '')}',
                                              createdAt: '',
                                            );
                                        _showUserProfileSheet(target, room);
                                      },
                                      child: CircleAvatar(
                                        radius: 17,
                                        backgroundColor: c.accentSoft,
                                        backgroundImage: hostDp.isNotEmpty
                                            ? NetworkImage(hostDp)
                                            : null,
                                        child: hostDp.isEmpty
                                            ? Text(
                                                room.hostName.isNotEmpty
                                                    ? room.hostName[0]
                                                          .toUpperCase()
                                                    : '?',
                                                style: TextStyle(
                                                  color: c.accent,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 14,
                                                ),
                                              )
                                            : null,
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        room.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text(
                                              room.hostName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: c.textSecondary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          CalyxLevelBadge(
                                            level:
                                                room.seats
                                                    .where(
                                                      (LiveSeat s) =>
                                                          s.user?.id ==
                                                          room.hostId,
                                                    )
                                                    .firstOrNull
                                                    ?.user
                                                    ?.level ??
                                                0,
                                            compact: true,
                                          ),
                                          const SizedBox(width: 6),
                                          InkWell(
                                            onTap: _onTapLike,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                const Icon(
                                                  Icons.favorite_rounded,
                                                  size: 12,
                                                  color: Colors.redAccent,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  '${room.likes}',
                                                  style: TextStyle(
                                                    color: c.textPrimary,
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (_showTapLikeBar) ...<Widget>[
                                        const SizedBox(height: 3),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          child: Container(
                                            width: 78,
                                            height: 4,
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                            alignment: Alignment.centerLeft,
                                            child: AnimatedContainer(
                                              duration: const Duration(
                                                milliseconds: 120,
                                              ),
                                              width:
                                                  78 * (_tapLikeCombo / 20.0),
                                              height: 4,
                                              color: Colors.redAccent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface.withValues(alpha: 0.9),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.amber.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Text(
                                        '🪙',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        '${room.coinsEarned}',
                                        style: const TextStyle(
                                          color: Colors.amber,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 5),
                                InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => _showViewersSheet(room),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.surface.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: c.cardBorder),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Icon(
                                          Icons.person_rounded,
                                          size: 13,
                                          color: c.accent,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          '${room.participantCount}',
                                          style: TextStyle(
                                            color: c.textPrimary,
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 2),
                                IconButton(
                                  tooltip: 'End / Leave Live',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 32,
                                    minHeight: 32,
                                  ),
                                  icon: Icon(
                                    Icons.power_settings_new_rounded,
                                    color: c.textPrimary,
                                    size: 22,
                                  ),
                                  onPressed: () async {
                                    await widget.store.leaveActiveLiveRoom();
                                    if (context.mounted) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),

                          // PK Score Bar
                          if (room.pk.active) _buildPkScoreBar(room, isHost, c),

                          // Live Goal (Centered above the boxes, rotates every 10s)
                          if (room.goals.isNotEmpty)
                            Builder(
                              builder: (BuildContext _) {
                                final LiveGoalItem g = room
                                    .goals[_goalCycleIdx % room.goals.length];
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    2,
                                    20,
                                    4,
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: isHost
                                        ? () => _showGoalSetupSheet(room)
                                        : null,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.surface.withValues(alpha: 0.9),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: c.accent.withValues(
                                            alpha: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              Text(
                                                g.emoji,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                ),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                'Live Goal: ${g.giftName}  ${g.current}/${g.target}',
                                                style: TextStyle(
                                                  color: c.textPrimary,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${g.percent}%',
                                                style: TextStyle(
                                                  color: c.accent,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              4,
                                            ),
                                            child: LinearProgressIndicator(
                                              value: g.progress,
                                              minHeight: 4,
                                              backgroundColor: c.canvas,
                                              valueColor:
                                                  AlwaysStoppedAnimation<Color>(
                                                    g.percent >= 100
                                                        ? Colors.amber
                                                        : c.accent,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          else if (isHost)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _showGoalSetupSheet(room),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: c.cardBorder),
                                  ),
                                  child: Text(
                                    '+ Set Live Goal',
                                    style: TextStyle(
                                      color: c.accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // 25% / 50% / 75% / 100% Goal Milestone Popup
                          if (_goalMilestoneBanner != null)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 3,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: <Color>[c.accent, Colors.pinkAccent],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _goalMilestoneBanner!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                ),
                              ),
                            ),

                          if (_teamPkMode || _pkWinStreak > 0)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 2,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.amberAccent),
                              ),
                              child: Text(
                                '${_teamPkMode ? '⚔️ 2v2 Team PK Active' : '⚔️ PK'} · 🔥 Win Streak: $_pkWinStreak',
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),

                          if (_luckyBoxCoins > 0)
                            GestureDetector(
                              onTap: () {
                                final int reward = _luckyBoxCoins;
                                setState(() => _luckyBoxCoins = 0);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      '🎁 Claimed $reward Coins from Lucky Box!',
                                    ),
                                  ),
                                );
                              },
                              child: Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: <Color>[
                                      Color(0xFFF59E0B),
                                      Color(0xFFEA580C),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Text(
                                  '🎁 Lucky Treasure Box: $_luckyBoxCoins Coins · Tap to Claim!',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),

                          if (_pinnedLinkTitle != null)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 2,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: c.accent),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.shopping_bag_outlined,
                                    color: c.accent,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      '📌 $_pinnedLinkTitle${(_pinnedLinkUrl ?? '').isNotEmpty ? ' · $_pinnedLinkUrl' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (isHost)
                                    GestureDetector(
                                      onTap: () => setState(() {
                                        _pinnedLinkTitle = null;
                                        _pinnedLinkUrl = null;
                                      }),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        color: Colors.white70,
                                        size: 16,
                                      ),
                                    ),
                                ],
                              ),
                            ),

                          if (_livePollQuestion != null &&
                              _livePollOptions.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 3,
                              ),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: c.accent),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          '📊 $_livePollQuestion',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      if (isHost)
                                        GestureDetector(
                                          onTap: () => setState(
                                            () => _livePollQuestion = null,
                                          ),
                                          child: const Icon(
                                            Icons.close_rounded,
                                            color: Colors.white70,
                                            size: 16,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: List<Widget>.generate(
                                      _livePollOptions.length,
                                      (int i) => ActionChip(
                                        label: Text(
                                          '${_livePollOptions[i]} (${_livePollVotes[i]})',
                                          style: const TextStyle(fontSize: 11),
                                        ),
                                        onPressed: () {
                                          setState(() => _livePollVotes[i]++);
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          if (isHost && room.handRaised.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.fromLTRB(14, 2, 14, 4),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: c.surfaceElevated.withValues(alpha: 0.92),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: c.accent.withValues(alpha: 0.7),
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.pan_tool_rounded,
                                    color: c.accent,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      room.handRaised.length == 1
                                          ? '${room.handRaised.first.name} wants to join'
                                          : '${room.handRaised.first.name} +${room.handRaised.length - 1} want to join',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _showHandQueueSheet(room),
                                    style: TextButton.styleFrom(
                                      minimumSize: Size.zero,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    child: const Text(
                                      'View',
                                      style: TextStyle(fontSize: 11.5),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  FilledButton(
                                    onPressed: () =>
                                        widget.store.updateLiveHand(
                                          action: 'approve',
                                          targetUserId:
                                              room.handRaised.first.id,
                                        ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: c.accent,
                                      minimumSize: Size.zero,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                    ),
                                    child: const Text(
                                      'Accept',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Main Stage Area - tap screen to Like
                          if (isFullScreenImmersive && isEdgeToEdgeStage)
                            const Spacer()
                          else
                            Expanded(
                              flex:
                                  (room.layout == 'side_by_side' ||
                                      room.layout == 'spotlight')
                                  ? 6
                                  : 1,
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTapDown: (TapDownDetails d) =>
                                    _onTapLikeAt(d.globalPosition),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isFullScreenImmersive ? 8 : 12,
                                    vertical: 4,
                                  ),
                                  child: _buildStageArea(room, isHost, myId, c),
                                ),
                              ),
                            ),

                          // Live Chat Feed: Transparent overlay in Video/Full-Screen, boxed in Voice Mode
                          if (isFullScreenImmersive)
                            Flexible(
                              flex: isEdgeToEdgeStage
                                  ? 0
                                  : ((room.layout == 'side_by_side' ||
                                            room.layout == 'spotlight')
                                        ? 4
                                        : 1),
                              fit: isEdgeToEdgeStage
                                  ? FlexFit.loose
                                  : FlexFit.tight,
                              child: SizedBox(
                                height: isEdgeToEdgeStage ? 180 : null,
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTapDown: (TapDownDetails d) =>
                                    _onTapLikeAt(d.globalPosition),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    2,
                                    92,
                                    4,
                                  ),
                                  child: ShaderMask(
                                    shaderCallback: (Rect bounds) {
                                      return const LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: <Color>[
                                          Colors.transparent,
                                          Colors.white,
                                          Colors.white,
                                        ],
                                        stops: <double>[0.0, 0.22, 1.0],
                                      ).createShader(bounds);
                                    },
                                    blendMode: BlendMode.dstIn,
                                    child: room.messages.isEmpty
                                        ? const SizedBox.shrink()
                                        : ListView.builder(
                                            reverse: true,
                                            itemCount: room.messages.length,
                                            itemBuilder: (BuildContext _, int idx) {
                                              final LiveChatMessage msg =
                                                  room.messages[room
                                                          .messages
                                                          .length -
                                                      1 -
                                                      idx];
                                              final bool isHostMsg =
                                                  msg.senderId == room.hostId;
                                              return Align(
                                                alignment: Alignment.centerLeft,
                                                child: Container(
                                                  margin:
                                                      const EdgeInsets.symmetric(
                                                        vertical: 2,
                                                      ),
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 9,
                                                        vertical: 4,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black
                                                        .withValues(
                                                          alpha: 0.36,
                                                        ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: RichText(
                                                    text: TextSpan(
                                                      children: <InlineSpan>[
                                                        TextSpan(
                                                          text:
                                                              '${msg.senderName} ',
                                                          style:
                                                              const TextStyle(
                                                                color: Color(
                                                                  0xFF4ADE80,
                                                                ),
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                fontSize: 12,
                                                              ),
                                                        ),
                                                        if (isHostMsg)
                                                          WidgetSpan(
                                                            alignment:
                                                                PlaceholderAlignment
                                                                    .middle,
                                                            child: Container(
                                                              margin:
                                                                  const EdgeInsets.only(
                                                                    right: 4,
                                                                  ),
                                                              padding:
                                                                  const EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        4,
                                                                    vertical: 1,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: c.accent
                                                                    .withValues(
                                                                      alpha:
                                                                          0.45,
                                                                    ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      4,
                                                                    ),
                                                              ),
                                                              child: const Text(
                                                                'Host',
                                                                style: TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 9,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w800,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        TextSpan(
                                                          text: msg.text,
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .white,
                                                                fontSize: 12,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                ),
                              ),
                            ),
                            )
                          else
                            Expanded(
                              flex: 3,
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTapDown: (TapDownDetails d) =>
                                    _onTapLikeAt(d.globalPosition),
                                child: Container(
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    8,
                                    10,
                                    8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.surface.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: c.cardBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        children: <Widget>[
                                          Icon(
                                            Icons.chat_bubble_outline_rounded,
                                            size: 13,
                                            color: c.accent,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Live Chat · Guests & Viewers (${room.messages.length})',
                                            style: TextStyle(
                                              color: c.textSecondary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Expanded(
                                        child: room.messages.isEmpty
                                            ? Center(
                                                child: Text(
                                                  'No messages yet — say hi below!',
                                                  style: TextStyle(
                                                    color: c.textSecondary,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              )
                                            : ListView.builder(
                                                reverse: true,
                                                itemCount: room.messages.length,
                                                itemBuilder: (BuildContext _, int idx) {
                                                  final LiveChatMessage msg =
                                                      room.messages[room
                                                              .messages
                                                              .length -
                                                          1 -
                                                          idx];
                                                  final bool isHostMsg =
                                                      msg.senderId ==
                                                      room.hostId;
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          vertical: 2.5,
                                                        ),
                                                    child: Row(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: <Widget>[
                                                        Expanded(
                                                          child: RichText(
                                                            text: TextSpan(
                                                              children: <InlineSpan>[
                                                                TextSpan(
                                                                  text:
                                                                      '${msg.senderName} ',
                                                                  style: TextStyle(
                                                                    color: c
                                                                        .accent,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w700,
                                                                    fontSize:
                                                                        12.5,
                                                                  ),
                                                                ),
                                                                if (isHostMsg)
                                                                  WidgetSpan(
                                                                    alignment:
                                                                        PlaceholderAlignment
                                                                            .middle,
                                                                    child: Container(
                                                                      margin: const EdgeInsets.only(
                                                                        right:
                                                                            5,
                                                                      ),
                                                                      padding: const EdgeInsets.symmetric(
                                                                        horizontal:
                                                                            5,
                                                                        vertical:
                                                                            1,
                                                                      ),
                                                                      decoration: BoxDecoration(
                                                                        color: c
                                                                            .accent
                                                                            .withValues(
                                                                              alpha: 0.25,
                                                                            ),
                                                                        borderRadius:
                                                                            BorderRadius.circular(
                                                                              4,
                                                                            ),
                                                                      ),
                                                                      child: Text(
                                                                        'Host',
                                                                        style: TextStyle(
                                                                          color:
                                                                              c.accent,
                                                                          fontSize:
                                                                              9.5,
                                                                          fontWeight:
                                                                              FontWeight.w800,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                TextSpan(
                                                                  text:
                                                                      msg.text,
                                                                  style: TextStyle(
                                                                    color: c
                                                                        .textPrimary,
                                                                    fontSize:
                                                                        12.5,
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  );
                                                },
                                              ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),

                          // Bottom Row: Type... + Guests + Coins + Gifts + Share + More
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Container(
                                    height: 38,
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: TextField(
                                      controller: _chatCtrl,
                                      textInputAction: TextInputAction.send,
                                      onSubmitted: (String val) {
                                        widget.store.sendLiveChat(val);
                                        _chatCtrl.clear();
                                      },
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Type...',
                                        hintStyle: TextStyle(
                                          color: Colors.white.withValues(
                                            alpha: 0.65,
                                          ),
                                          fontSize: 13,
                                        ),
                                        border: InputBorder.none,
                                        isDense: true,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 9,
                                            ),
                                        suffixIcon: IconButton(
                                          padding: EdgeInsets.zero,
                                          icon: Icon(
                                            Icons.send_rounded,
                                            color: c.accent,
                                            size: 18,
                                          ),
                                          onPressed: () {
                                            widget.store.sendLiveChat(
                                              _chatCtrl.text,
                                            );
                                            _chatCtrl.clear();
                                          },
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                _CircleIconBtn(
                                  icon: Icons.people_outline_rounded,
                                  noBox: true,
                                  customIcon: const SizedBox(
                                    width: 24,
                                    height: 22,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: <Widget>[
                                        Positioned(
                                          left: 0,
                                          top: 1,
                                          child: Icon(
                                            Icons.person_rounded,
                                            color: Color(0xFFFFD54F),
                                            size: 17,
                                          ),
                                        ),
                                        Positioned(
                                          right: 0,
                                          top: 3,
                                          child: Icon(
                                            Icons.person_rounded,
                                            color: Color(0xFF10B981),
                                            size: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  color: isHost && room.handRaised.isNotEmpty
                                      ? c.accent
                                      : c.textPrimary,
                                  badgeCount: isHost
                                      ? room.handRaised.length
                                      : 0,
                                  tooltip: isHost
                                      ? 'Guest Requests'
                                      : 'Request Seat',
                                  onTap: () {
                                    if (isHost) {
                                      _showHandQueueSheet(room);
                                    } else if (mySeat == null) {
                                      widget.store.updateLiveHand(
                                        action: amHandRaised
                                            ? 'lower'
                                            : 'raise',
                                      );
                                    }
                                  },
                                ),
                                const SizedBox(width: 4),
                                _CircleIconBtn(
                                  icon: Icons.monetization_on_outlined,
                                  noBox: true,
                                  color: Colors.amber,
                                  tooltip: 'Coins Wallet',
                                  onTap: () =>
                                      showWalletSheet(context, widget.store),
                                ),
                                const SizedBox(width: 4),
                                _CircleIconBtn(
                                  icon: Icons.card_giftcard_rounded,
                                  noBox: true,
                                  color: Colors.pinkAccent,
                                  tooltip: 'Send Gift',
                                  onTap: () => _showGiftSheet(room),
                                ),
                                const SizedBox(width: 4),
                                _CircleIconBtn(
                                  icon: Icons.reply_rounded,
                                  noBox: true,
                                  flipX: true,
                                  color: c.textPrimary,
                                  tooltip: 'Share Live',
                                  onTap: () => _showShareLiveSheet(room),
                                ),
                                const SizedBox(width: 4),
                                _CircleIconBtn(
                                  icon: Icons.auto_fix_high_rounded,
                                  noBox: true,
                                  color: c.textPrimary,
                                  tooltip: 'Enhance & Background',
                                  onTap: _showEnhanceDesignSheet,
                                ),
                                const SizedBox(width: 4),
                                _CircleIconBtn(
                                  icon: Icons.more_horiz_rounded,
                                  noBox: true,
                                  color: c.textPrimary,
                                  tooltip: 'More Controls',
                                  onTap: () =>
                                      _showMoreControlsSheet(room, mySeat),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_particles.isNotEmpty)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Stack(
                            children: _particles.map((_LikeParticle p) {
                              return TweenAnimationBuilder<double>(
                                key: ValueKey<int>(p.id),
                                tween: Tween<double>(begin: 0.0, end: 1.0),
                                duration: Duration(milliseconds: p.durationMs),
                                builder: (BuildContext _, double t, __) {
                                  final double curve = Curves.easeOut.transform(
                                    t,
                                  );
                                  final Offset pos = Offset.lerp(
                                    p.start,
                                    p.end,
                                    curve,
                                  )!;
                                  final double sway =
                                      math.sin(t * math.pi * 2) * 10;
                                  final double opacity = t < 0.7
                                      ? 1.0
                                      : ((1.0 - t) / 0.3).clamp(0.0, 1.0);
                                  return Positioned(
                                    left: pos.dx + sway - p.size * 0.5,
                                    top: pos.dy - p.size * 0.5,
                                    child: Opacity(
                                      opacity: opacity,
                                      child: Icon(
                                        p.emoji == '🌸' ||
                                                p.emoji == '🌺' ||
                                                p.emoji == '🌷' ||
                                                p.emoji == '💐'
                                            ? Icons.local_florist_rounded
                                            : (p.emoji == '✨'
                                                  ? Icons.auto_awesome_rounded
                                                  : Icons.favorite_rounded),
                                        size: p.size,
                                        color: p.emoji == '💚'
                                            ? const Color(0xFF22C55E)
                                            : (p.emoji == '✨'
                                                  ? const Color(0xFFFBBF24)
                                                  : (p.emoji == '🌸' ||
                                                            p.emoji == '🌷'
                                                        ? const Color(
                                                            0xFFF472B6,
                                                          )
                                                        : const Color(
                                                            0xFFEF4444,
                                                          ))),
                                      ),
                                    ),
                                  );
                                },
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    if (giftBanner != null)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _GiftStageOverlay(
                            key: ValueKey<String>(giftBanner.id),
                            gift: giftBanner,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  void _showMoreControlsSheet(LiveRoom room, LiveSeat? mySeat) {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (room.hostId == widget.store.currentUser?.id)
                  ListTile(
                    leading: Icon(Icons.grid_view_rounded, color: c.accent),
                    title: const Text('Room Grids & Settings'),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _showLiveSettingsSheet(room);
                    },
                  ),
                ListTile(
                leading: Icon(
                  widget.store.isLoungeMuted
                      ? Icons.mic_off_rounded
                      : Icons.mic_rounded,
                  color: c.accent,
                ),
                title: Text(
                  widget.store.isLoungeMuted ? 'Unmute Mic' : 'Mute Mic',
                ),
                onTap: () {
                  widget.store.toggleLoungeMute();
                  Navigator.of(ctx).pop();
                },
              ),
              ListTile(
                leading: Icon(
                  widget.store.isLoungeSpeakerOn
                      ? Icons.volume_up_rounded
                      : Icons.hearing_rounded,
                  color: c.accent,
                ),
                title: Text(
                  widget.store.isLoungeSpeakerOn
                      ? 'Speaker On'
                      : 'Earpiece Mode',
                ),
                onTap: () {
                  widget.store.toggleLoungeSpeaker();
                  Navigator.of(ctx).pop();
                },
              ),
              if (mySeat != null)
                ListTile(
                  leading: Icon(
                    mySeat.videoOn
                        ? Icons.videocam_rounded
                        : Icons.videocam_off_rounded,
                    color: c.accent,
                  ),
                  title: Text(
                    mySeat.videoOn ? 'Turn Camera Off' : 'Turn Camera On',
                  ),
                  onTap: () {
                    widget.store.updateLiveSeat(
                      seatIndex: mySeat.index,
                      action: 'video',
                    );
                    Navigator.of(ctx).pop();
                  },
                ),
              if (mySeat != null && mySeat.videoOn)
                ListTile(
                  leading: Icon(Icons.cameraswitch_rounded, color: c.accent),
                  title: Text(
                    widget.store.isLiveFrontCamera
                        ? 'Switch to Back Camera'
                        : 'Switch to Front Camera',
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    widget.store.switchLiveCamera();
                  },
                ),
              if (mySeat != null)
                ListTile(
                  leading: Icon(
                    Icons.photo_camera_front_rounded,
                    color: c.accent,
                  ),
                  title: const Text('Set Video Box Picture (Camera Off)'),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final FilePickerResult? res = await FilePicker.platform
                        .pickFiles(type: FileType.image, withData: true);
                    if (res == null || res.files.isEmpty) return;
                    final PlatformFile file = res.files.first;
                    final Uint8List? data = file.bytes;
                    if (data == null || data.isEmpty) return;
                    final String? url = await widget.store.uploadLiveMedia(
                      fileName: file.name,
                      bytes: data,
                      mimeType: 'image/jpeg',
                    );
                    if (url != null && mounted) {
                      setState(() {
                        _seatBoxImages[mySeat.index] = url;
                      });
                      if (mySeat.videoOn) {
                        await widget.store.updateLiveSeat(
                          seatIndex: mySeat.index,
                          action: 'video',
                        );
                      }
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Video box picture updated (DP unchanged)!',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ListTile(
                leading: Icon(Icons.wallpaper_rounded, color: c.accent),
                title: const Text('Set Live Background Image'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showBackgroundPickerSheet();
                },
              ),
              ListTile(
                leading: const Text('🪙', style: TextStyle(fontSize: 20)),
                title: Text(
                  'Coins Wallet (${widget.store.currentCoins} · Lv.${widget.store.currentLevel})',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showWalletSheet(context, widget.store);
                },
              ),
              ListTile(
                leading: Icon(Icons.poll_rounded, color: c.accent),
                title: const Text('Start LIVE Audience Poll'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showLivePollSheet();
                },
              ),
              ListTile(
                leading: const Text('🎁', style: TextStyle(fontSize: 20)),
                title: const Text('Drop Lucky Treasure Box (100 Coins)'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _luckyBoxCoins = 100);
                },
              ),
              ListTile(
                leading: const Icon(Icons.groups_rounded, color: Colors.amber),
                title: Text(
                  _teamPkMode
                      ? 'Switch to 1v1 PK (Streak: $_pkWinStreak)'
                      : 'Enable 2v2 Team PK + Win Streak',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _teamPkMode = !_teamPkMode;
                    if (_teamPkMode) _pkWinStreak++;
                  });
                },
              ),
              ListTile(
                leading: Icon(Icons.push_pin_rounded, color: c.accent),
                title: const Text('Pin Link / Product Card'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showPinnedLinkSheet();
                },
              ),
              ListTile(
                leading: Icon(
                  _replaySaved
                      ? Icons.check_circle_rounded
                      : Icons.video_file_outlined,
                  color: c.accent,
                ),
                title: Text(
                  _replaySaved
                      ? 'LIVE Replay & Highlights Saved'
                      : 'Save LIVE Replay & Highlights',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  setState(() => _replaySaved = true);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('LIVE Replay saved to your Studio!'),
                    ),
                  );
                },
              ),
              ListTile(
                leading: Icon(
                  Icons.picture_in_picture_alt_rounded,
                  color: c.textPrimary,
                ),
                title: const Text('Minimize to Floating Bar'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  widget.store.setLiveMinimized(true);
                  Navigator.of(context).pop();
                },
              ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showLivePollSheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController qCtrl = TextEditingController(
      text: 'Which team wins this round?',
    );
    final TextEditingController o1Ctrl = TextEditingController(text: 'Team A');
    final TextEditingController o2Ctrl = TextEditingController(text: 'Team B');
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Start LIVE Poll',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: qCtrl,
                decoration: const InputDecoration(labelText: 'Poll Question'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: o1Ctrl,
                decoration: const InputDecoration(labelText: 'Option 1'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: o2Ctrl,
                decoration: const InputDecoration(labelText: 'Option 2'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    setState(() {
                      _livePollQuestion = qCtrl.text.trim();
                      _livePollOptions = <String>[
                        o1Ctrl.text.trim().isEmpty
                            ? 'Yes'
                            : o1Ctrl.text.trim(),
                        o2Ctrl.text.trim().isEmpty
                            ? 'No'
                            : o2Ctrl.text.trim(),
                      ];
                      _livePollVotes = <int>[0, 0];
                    });
                    Navigator.of(ctx).pop();
                  },
                  style: FilledButton.styleFrom(backgroundColor: c.accent),
                  child: const Text('Launch Poll'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showPinnedLinkSheet() {
    final CalyxColors c = context.calyx;
    final TextEditingController tCtrl = TextEditingController();
    final TextEditingController uCtrl = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Pin Product / Link on LIVE',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: tCtrl,
                decoration: const InputDecoration(
                  labelText: 'Title / Product Name',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: uCtrl,
                decoration: const InputDecoration(
                  labelText: 'Link / Price (optional)',
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (tCtrl.text.trim().isEmpty) return;
                    setState(() {
                      _pinnedLinkTitle = tCtrl.text.trim();
                      _pinnedLinkUrl = uCtrl.text.trim();
                    });
                    Navigator.of(ctx).pop();
                  },
                  style: FilledButton.styleFrom(backgroundColor: c.accent),
                  child: const Text('Pin on Screen'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEnhanceDesignSheet() {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        Widget tile(IconData icon, String label, VoidCallback onTap) {
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
                decoration: BoxDecoration(
                  color: c.canvas,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, color: c.textPrimary, size: 19),
                    const SizedBox(width: 8),
                    Text(
                      label,
                      style: TextStyle(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    tile(Icons.face_retouching_natural_rounded, 'Beautify', () {
                      Navigator.of(ctx).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Beautify filter enabled!')),
                      );
                    }),
                    const SizedBox(width: 10),
                    tile(Icons.auto_awesome_rounded, 'Effects', () {
                      Navigator.of(ctx).pop();
                      _showSoundboardSheet();
                    }),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'Design',
                  style: TextStyle(
                    color: c.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    tile(Icons.wallpaper_rounded, 'Background', () {
                      Navigator.of(ctx).pop();
                      _showBackgroundPickerSheet();
                    }),
                    const SizedBox(width: 10),
                    tile(Icons.push_pin_outlined, 'Note / Headline', () {
                      Navigator.of(ctx).pop();
                      _showPinnedLinkSheet();
                    }),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    tile(Icons.emoji_emotions_outlined, 'Stickers', () {
                      Navigator.of(ctx).pop();
                      _showSoundboardSheet();
                    }),
                    const SizedBox(width: 10),
                    tile(Icons.graphic_eq_rounded, 'Sound effects', () {
                      Navigator.of(ctx).pop();
                      _showSoundboardSheet();
                    }),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showBackgroundPickerSheet() {
    final CalyxColors c = context.calyx;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Live Background Image',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    final FilePickerResult? res = await FilePicker.platform
                        .pickFiles(type: FileType.image, withData: true);
                    if (res == null || res.files.isEmpty) return;
                    final PlatformFile file = res.files.first;
                    final Uint8List? data = file.bytes;
                    if (data == null || data.isEmpty) return;
                    final String? url = await widget.store.uploadLiveMedia(
                      fileName: file.name,
                      bytes: data,
                      mimeType: 'image/jpeg',
                    );
                    if (url != null && mounted) {
                      setState(() {
                        _stageBgImageUrl = url;
                        _stageBgPreset = null;
                      });
                    }
                  },
                  style: FilledButton.styleFrom(backgroundColor: c.accent),
                  icon: const Icon(Icons.photo_library_rounded),
                  label: const Text('Upload Image from Gallery'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Map<String, String>>[
                    <String, String>{'id': 'default', 'label': 'Emerald Dark'},
                    <String, String>{'id': 'sunset', 'label': 'Sunset Glow'},
                    <String, String>{'id': 'neon', 'label': 'Neon Stage'},
                    <String, String>{'id': 'galaxy', 'label': 'Galaxy Night'},
                  ].map((Map<String, String> item) {
                    final String id = item['id']!;
                    final bool sel =
                        _stageBgImageUrl == null &&
                        (_stageBgPreset ?? 'default') == id;
                    return ChoiceChip(
                      label: Text(item['label']!),
                      selected: sel,
                      onSelected: (_) {
                        setState(() {
                          _stageBgImageUrl = null;
                          _stageBgPreset = id == 'default' ? null : id;
                        });
                        Navigator.of(ctx).pop();
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showViewersSheet(LiveRoom room) {
    final CalyxColors c = context.calyx;
    final String myId = widget.store.currentUser?.id ?? '';
    final bool isHost = room.hostId == myId;
    final List<LiveSeat> speakerSeats = room.seats
        .where((LiveSeat s) => s.user != null)
        .toList();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: c.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Watching Live (${room.participantCount})',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                if (speakerSeats.isNotEmpty) ...<Widget>[
                  Text(
                    'On Stage (${speakerSeats.length})',
                    style: TextStyle(
                      color: c.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...speakerSeats.map((LiveSeat s) {
                    final UserAccount u = s.user!;
                    final bool isGuest = u.id != room.hostId;
                    final bool isMod = room.moderatorIds.contains(u.id);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.accentSoft,
                        child: Text(
                          u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                          style: TextStyle(color: c.accent),
                        ),
                      ),
                      title: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              u.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (u.isVerified)
                            CalyxVerifiedBadge(tier: u.verifiedTier),
                          if (isMod) ...<Widget>[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blueAccent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'MOD',
                                style: TextStyle(
                                  color: Colors.blueAccent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text('@${u.handle}'),
                      trailing: isHost && isGuest
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: isMod
                                      ? 'Remove Moderator'
                                      : 'Make Moderator',
                                  icon: Icon(
                                    isMod
                                        ? Icons.shield_rounded
                                        : Icons.shield_outlined,
                                    color: isMod
                                        ? Colors.blueAccent
                                        : c.textSecondary,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    widget.store.updateLiveSeat(
                                      seatIndex: -1,
                                      action: isMod ? 'remove_mod' : 'make_mod',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Drop from Guest',
                                  icon: const Icon(
                                    Icons.person_remove_rounded,
                                    color: Colors.orange,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    widget.store.updateLiveSeat(
                                      seatIndex: s.index,
                                      action: 'kick',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                                IconButton(
                                  tooltip: 'Block from Live',
                                  icon: Icon(
                                    Icons.block_rounded,
                                    color: c.danger,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    widget.store.updateLiveSeat(
                                      seatIndex: -1,
                                      action: 'block',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                              ],
                            )
                          : null,
                    );
                  }),
                ],
                if (room.listeners.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Text(
                    'Guests & Viewers (${room.listeners.length})',
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...room.listeners.map((UserAccount u) {
                    final bool isMod = room.moderatorIds.contains(u.id);
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: c.canvas,
                        child: Text(
                          u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                        ),
                      ),
                      title: Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              u.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (u.isVerified)
                            CalyxVerifiedBadge(tier: u.verifiedTier),
                          if (isMod) ...<Widget>[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blueAccent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'MOD',
                                style: TextStyle(
                                  color: Colors.blueAccent,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      subtitle: Text('@${u.handle}'),
                      trailing: isHost && u.id != room.hostId
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: isMod
                                      ? 'Remove Moderator'
                                      : 'Make Moderator',
                                  icon: Icon(
                                    isMod
                                        ? Icons.shield_rounded
                                        : Icons.shield_outlined,
                                    color: isMod
                                        ? Colors.blueAccent
                                        : c.textSecondary,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    widget.store.updateLiveSeat(
                                      seatIndex: -1,
                                      action: isMod ? 'remove_mod' : 'make_mod',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                                TextButton(
                                  onPressed: () {
                                    widget.store.updateLiveHand(
                                      action: 'invite',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                  child: const Text('Add Guest'),
                                ),
                                IconButton(
                                  tooltip: 'Block from Live',
                                  icon: Icon(
                                    Icons.block_rounded,
                                    color: c.danger,
                                    size: 20,
                                  ),
                                  onPressed: () {
                                    widget.store.updateLiveSeat(
                                      seatIndex: -1,
                                      action: 'block',
                                      targetUserId: u.id,
                                    );
                                    Navigator.of(ctx).pop();
                                  },
                                ),
                              ],
                            )
                          : null,
                    );
                  }),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPkScoreBar(LiveRoom room, bool isHost, CalyxColors c) {
    final int total = room.pk.leftScore + room.pk.rightScore;
    final double ratio = total == 0 ? 0.5 : (room.pk.leftScore / total);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '${room.pk.leftName}: ${room.pk.leftScore}',
                style: TextStyle(
                  color: c.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber),
                ),
                child: Text(
                  'PK · ${_formatPkTime(_pkRemainingSec)}',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
              Text(
                '${room.pk.rightName}: ${room.pk.rightScore}',
                style: const TextStyle(
                  color: Colors.pinkAccent,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: (ratio * 100).round().clamp(5, 95),
                    child: Container(color: c.accent),
                  ),
                  Expanded(
                    flex: ((1 - ratio) * 100).round().clamp(5, 95),
                    child: Container(color: Colors.pinkAccent),
                  ),
                ],
              ),
            ),
          ),
          if (isHost)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => widget.store.updateLiveMode(pkReset: true),
                child: const Text('Reset PK Timer & Score'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStageArea(
    LiveRoom room,
    bool isHost,
    String myId,
    CalyxColors c,
  ) {
    final bool isVoiceMode = room.mode == 'voice';
    Widget tileFor(
      LiveSeat s, {
      bool compact = true,
      bool isBig = false,
      bool transparent = false,
      bool edgeToEdge = false,
      String? labelOverride,
      Color? accentColor,
    }) {
      return _SeatTile(
        seat: s,
        labelOverride: labelOverride,
        accent: accentColor ?? c.accent,
        compact: compact,
        isBigScreen: isBig,
        transparent: transparent,
        edgeToEdge: edgeToEdge,
        bgImageUrl: s.user?.id == room.hostId ? _stageBgImageUrl : null,
        bgPreset: s.user?.id == room.hostId ? _stageBgPreset : null,
        boxImageUrl: _seatBoxImages[s.index],
        isCircle: isVoiceMode,
        isHostSeat: s.user?.id == room.hostId,
        videoRenderer: s.user == null
            ? null
            : widget.store.liveVideoRendererFor(s.user!.id),
        mirrorVideo: s.user?.id == myId && widget.store.isLiveFrontCamera,
        onTap: () => _onSeatTap(room, s, isHost, myId),
      );
    }

    final LiveSeat mainHostSeat = room.seats.firstWhere(
      (LiveSeat s) => s.user?.id == room.hostId,
      orElse: () =>
          room.seats.isNotEmpty ? room.seats.first : const LiveSeat(index: 0),
    );
    final List<LiveSeat> otherSeats = room.seats
        .where((LiveSeat s) => s.index != mainHostSeat.index)
        .toList();

    if (room.layout == 'fluid_panel') {
      final List<LiveSeat> pipSeats = otherSeats.take(2).toList();
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: tileFor(
              mainHostSeat,
              compact: false,
              isBig: true,
              edgeToEdge: true,
            ),
          ),
          Positioned(
            right: 10,
            bottom: isVoiceMode ? 8 : 78,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: pipSeats.map((LiveSeat s) {
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: 88,
                    height: 88,
                    child: tileFor(s, compact: true),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      );
    }

    if (room.layout == 'fluid_grid') {
      final LiveSeat rightTop = otherSeats.isNotEmpty
          ? otherSeats[0]
          : const LiveSeat(index: 1);
      final LiveSeat rightBottom = otherSeats.length > 1
          ? otherSeats[1]
          : const LiveSeat(index: 2);
      return Padding(
        padding: EdgeInsets.fromLTRB(
          6,
          isVoiceMode ? 6 : 108,
          6,
          isVoiceMode ? 6 : 78,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: tileFor(mainHostSeat, compact: false, isBig: true),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(child: tileFor(rightTop, compact: true)),
                  const SizedBox(height: 6),
                  Expanded(child: tileFor(rightBottom, compact: true)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    Widget buildFourByTwoGrid(List<LiveSeat> seats) {
      return LayoutBuilder(
        builder: (BuildContext _, BoxConstraints box) {
          const double spacing = 5.0;
          final double tileW = (box.maxWidth - spacing * 3) / 4;
          final double tileH = ((box.maxHeight - spacing) / 2).clamp(
            36.0,
            180.0,
          );
          final double ratio = (tileW / tileH).clamp(0.75, 2.20);
          return GridView.builder(
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: ratio,
            ),
            itemCount: seats.length,
            itemBuilder: (BuildContext _, int i) => tileFor(seats[i]),
          );
        },
      );
    }

    if (room.layout == 'side_by_side') {
      final LiveSeat secondTop = otherSeats.isNotEmpty
          ? otherSeats.first
          : const LiveSeat(index: 1);
      final List<LiveSeat> bottomGrid = otherSeats.skip(1).take(8).toList();
      return Column(
        children: <Widget>[
          AspectRatio(
            aspectRatio: 2.03,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: tileFor(mainHostSeat, compact: false, isBig: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: AspectRatio(
                    aspectRatio: 1.0,
                    child: tileFor(secondTop, compact: false, isBig: true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(child: buildFourByTwoGrid(bottomGrid)),
        ],
      );
    }

    if (room.layout == 'spotlight') {
      final List<LiveSeat> bottomGrid = otherSeats.take(8).toList();
      return Column(
        children: <Widget>[
          Expanded(
            flex: 6,
            child: tileFor(mainHostSeat, compact: false, isBig: true),
          ),
          const SizedBox(height: 6),
          Expanded(flex: 5, child: buildFourByTwoGrid(bottomGrid)),
        ],
      );
    }

    if (room.layout == 'roundtable_1') {
      final List<LiveSeat> leftCol = otherSeats.take(4).toList();
      final List<LiveSeat> rightCol = otherSeats.skip(4).take(4).toList();
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: tileFor(
              mainHostSeat,
              compact: false,
              isBig: true,
              edgeToEdge: true,
            ),
          ),
          Positioned(
            left: 6,
            top: isVoiceMode ? 6 : 112,
            bottom: isVoiceMode ? 6 : 206,
            width: 72,
            child: Column(
              children: leftCol
                  .map(
                    (LiveSeat s) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: tileFor(s, transparent: true),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          Positioned(
            right: 6,
            top: isVoiceMode ? 6 : 112,
            bottom: isVoiceMode ? 6 : 206,
            width: 72,
            child: Column(
              children: rightCol
                  .map(
                    (LiveSeat s) => Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Center(
                          child: AspectRatio(
                            aspectRatio: 1.0,
                            child: tileFor(s, transparent: true),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      );
    }

    if (room.layout == 'roundtable_2') {
      final List<LiveSeat> leftCol = otherSeats.take(4).toList();
      final List<LiveSeat> rightCol = otherSeats.skip(4).take(4).toList();
      return Padding(
        padding: EdgeInsets.fromLTRB(
          6,
          isVoiceMode ? 6 : 108,
          6,
          isVoiceMode ? 6 : 78,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              width: 74,
              child: Column(
                children: leftCol
                    .map(
                      (LiveSeat s) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: tileFor(s),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: tileFor(mainHostSeat, compact: false, isBig: true),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 74,
              child: Column(
                children: rightCol
                    .map(
                      (LiveSeat s) => Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: tileFor(s),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      );
    }

    if (room.layout == 'pk') {
      final List<LiveSeat> occupied = room.seats
          .where((LiveSeat s) => s.user != null)
          .toList();
      final LiveSeat? left = occupied.isNotEmpty ? occupied[0] : null;
      final LiveSeat? right = occupied.length > 1 ? occupied[1] : null;
      return Row(
        children: <Widget>[
          Expanded(
            child: _SeatTile(
              seat: left ?? const LiveSeat(index: 0),
              labelOverride: room.pk.leftName,
              accent: c.accent,
              boxImageUrl: _seatBoxImages[(left ?? const LiveSeat(index: 0)).index],
              isCircle: isVoiceMode,
              videoRenderer: left?.user == null
                  ? null
                  : widget.store.liveVideoRendererFor(left!.user!.id),
              mirrorVideo:
                  left?.user?.id == myId && widget.store.isLiveFrontCamera,
              onTap: () {
                if (left != null) _onSeatTap(room, left, isHost, myId);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _SeatTile(
              seat: right ?? const LiveSeat(index: 1),
              labelOverride: room.pk.rightName,
              accent: Colors.pinkAccent,
              boxImageUrl: _seatBoxImages[(right ?? const LiveSeat(index: 1)).index],
              isCircle: isVoiceMode,
              videoRenderer: right?.user == null
                  ? null
                  : widget.store.liveVideoRendererFor(right!.user!.id),
              mirrorVideo:
                  right?.user?.id == myId && widget.store.isLiveFrontCamera,
              onTap: () =>
                  _onSeatTap(room, right ?? room.seats[1], isHost, myId),
            ),
          ),
        ],
      );
    }

    if (room.layout == 'big_screen') {
      final List<LiveSeat> occupied = room.seats
          .where((LiveSeat s) => s.user != null)
          .toList();
      LiveSeat? mainSeat;
      for (final LiveSeat s in occupied) {
        if (s.user?.id == room.bigScreenUserId) {
          mainSeat = s;
          break;
        }
      }
      mainSeat ??= occupied.isNotEmpty
          ? occupied.first
          : const LiveSeat(index: 0);
      final List<LiveSeat> occupiedSide = occupied
          .where((LiveSeat s) => s.index != mainSeat!.index)
          .toList();
      final List<LiveSeat> sideSeats = occupiedSide.isNotEmpty
          ? occupiedSide
          : room.seats
                .where((LiveSeat s) => s.index != mainSeat!.index)
                .take(3)
                .toList();
      if (!isVoiceMode) {
        final List<LiveSeat> threeRight = sideSeats.take(3).toList();
        return Padding(
          padding: const EdgeInsets.fromLTRB(6, 108, 6, 78),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                flex: 2,
                child: _SeatTile(
                  seat: mainSeat,
                  accent: c.accent,
                  isBigScreen: true,
                  boxImageUrl: _seatBoxImages[mainSeat.index],
                  isHostSeat: mainSeat.user?.id == room.hostId,
                  videoRenderer: mainSeat.user == null
                      ? null
                      : widget.store.liveVideoRendererFor(mainSeat.user!.id),
                  mirrorVideo:
                      mainSeat.user?.id == myId && widget.store.isLiveFrontCamera,
                  onTap: () => _onSeatTap(room, mainSeat!, isHost, myId),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 1,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (int i = 0; i < 3; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: 6),
                      Expanded(
                        child: i < threeRight.length
                            ? _SeatTile(
                                seat: threeRight[i],
                                accent: c.accent,
                                compact: true,
                                boxImageUrl: _seatBoxImages[threeRight[i].index],
                                isHostSeat:
                                    threeRight[i].user?.id == room.hostId,
                                videoRenderer: threeRight[i].user == null
                                    ? null
                                    : widget.store.liveVideoRendererFor(
                                        threeRight[i].user!.id,
                                      ),
                                mirrorVideo: threeRight[i].user?.id == myId &&
                                    widget.store.isLiveFrontCamera,
                                onTap: () {
                                  final LiveSeat s = threeRight[i];
                                  if (isHost && s.user != null) {
                                    widget.store.updateLiveMode(
                                      bigScreenUserId: s.user!.id,
                                    );
                                  } else {
                                    _onSeatTap(room, s, isHost, myId);
                                  }
                                },
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      }
      return Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: _SeatTile(
              seat: mainSeat,
              accent: c.accent,
              isBigScreen: true,
              boxImageUrl: _seatBoxImages[mainSeat.index],
              isCircle: isVoiceMode,
              videoRenderer: mainSeat.user == null
                  ? null
                  : widget.store.liveVideoRendererFor(mainSeat.user!.id),
              mirrorVideo:
                  mainSeat.user?.id == myId && widget.store.isLiveFrontCamera,
              onTap: () => _onSeatTap(room, mainSeat!, isHost, myId),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 96,
            child: ListView.separated(
              itemCount: sideSeats.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (BuildContext _, int idx) {
                final LiveSeat s = sideSeats[idx];
                return SizedBox(
                  height: 92,
                  child: _SeatTile(
                    seat: s,
                    accent: c.accent,
                    compact: true,
                    boxImageUrl: _seatBoxImages[s.index],
                    isCircle: isVoiceMode,
                    videoRenderer: s.user == null
                        ? null
                        : widget.store.liveVideoRendererFor(s.user!.id),
                    mirrorVideo: s.user?.id == myId && widget.store.isLiveFrontCamera,
                    onTap: () {
                      if (isHost && s.user != null) {
                        widget.store.updateLiveMode(
                          bigScreenUserId: s.user!.id,
                        );
                      } else {
                        _onSeatTap(room, s, isHost, myId);
                      }
                    },
                  ),
                );
              },
            ),
          ),
        ],
      );
    }

    if (room.layout == 'stage') {
      final List<LiveSeat> occupied = room.seats
          .where((LiveSeat s) => s.user != null)
          .toList();
      final LiveSeat soloSeat = mainHostSeat;
      final UserAccount? hostUser = soloSeat.user;
      final RTCVideoRenderer? soloRenderer = hostUser == null
          ? null
          : widget.store.liveVideoRendererFor(hostUser.id);
      final List<LiveSeat> rightGuests = occupied
          .where((LiveSeat s) => s.index != soloSeat.index)
          .take(10)
          .toList();
      return SizedBox.expand(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                if (room.mode == 'video' &&
                    soloSeat.videoOn &&
                    soloRenderer != null)
                  (_stageBgImageUrl != null || _stageBgPreset != null)
                      ? Center(
                          child: FractionallySizedBox(
                            widthFactor: 0.76,
                            heightFactor: 0.64,
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFFFD54F),
                                  width: 2.5,
                                ),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.45),
                                    blurRadius: 16,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: RTCVideoView(
                                  soloRenderer,
                                  key: ValueKey<String>(
                                    'solo_${soloRenderer.hashCode}_${widget.store.isLiveFrontCamera}',
                                  ),
                                  mirror: hostUser?.id == myId &&
                                      widget.store.isLiveFrontCamera,
                                  objectFit: RTCVideoViewObjectFit
                                      .RTCVideoViewObjectFitCover,
                                ),
                              ),
                            ),
                          ),
                        )
                      : RTCVideoView(
                          soloRenderer,
                          key: ValueKey<String>(
                            'solo_full_${soloRenderer.hashCode}_${widget.store.isLiveFrontCamera}',
                          ),
                          mirror: hostUser?.id == myId &&
                              widget.store.isLiveFrontCamera,
                          objectFit:
                              RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                        )
                else if (_seatBoxImages[soloSeat.index] != null &&
                    _seatBoxImages[soloSeat.index]!.isNotEmpty)
                  Positioned.fill(
                    child: Image.network(
                      _seatBoxImages[soloSeat.index]!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                    ),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          c.accent.withValues(alpha: 0.22),
                          c.surface.withValues(alpha: 0.65),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: c.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: c.accent, width: 2.5),
                          ),
                          child: CircleAvatar(
                            radius: 44,
                            backgroundColor: c.accentSoft,
                            child: Text(
                              (hostUser?.name ?? room.hostName).isNotEmpty
                                  ? (hostUser?.name ?? room.hostName)[0]
                                        .toUpperCase()
                                  : '?',
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              hostUser?.name ?? room.hostName,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (hostUser?.isVerified == true)
                              CalyxVerifiedBadge(
                                tier: hostUser!.verifiedTier,
                                size: 16,
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            CalyxLevelBadge(level: hostUser?.level ?? 0),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: c.accent.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                room.mode == 'video'
                                    ? 'Solo Video Live'
                                    : 'Solo Live',
                                style: TextStyle(
                                  color: c.accent,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Tap screen anywhere to ❤️ Like',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              if (rightGuests.isNotEmpty)
                Positioned(
                  right: 10,
                  top: 106,
                  bottom: isVoiceMode ? 10 : 78,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: SingleChildScrollView(
                      reverse: true,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        verticalDirection: VerticalDirection.up,
                        children: rightGuests.map((LiveSeat g) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: SizedBox(
                              width: 78,
                              height: 78,
                              child: tileFor(g, compact: true),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // Video Mode Fixed Grid: 3x3 equal rectangular boxes (Host + 8 Guests)
    if (!isVoiceMode) {
      final List<LiveSeat> fixedNine = room.seats.take(9).toList();
      return LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          const double spacing = 5.0;
          final double gridW = math.min(box.maxWidth, 460.0);
          final double availH = box.maxHeight;
          final double tileW = (gridW - spacing * 2) / 3;
          final double tileH = ((availH - spacing * 2) / 3).clamp(40.0, 220.0);
          final double tileRatio = (tileW / tileH).clamp(0.85, 1.35);
          final double finalTileH = tileW / tileRatio;
          final double gridH = math.min(
            availH,
            finalTileH * 3 + spacing * 2,
          );
          return Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: gridW,
              height: gridH,
              child: GridView.builder(
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: spacing,
                  crossAxisSpacing: spacing,
                  childAspectRatio: tileRatio,
                ),
                itemCount: fixedNine.length,
                itemBuilder: (BuildContext _, int idx) {
                  final LiveSeat s = fixedNine[idx];
                  return _SeatTile(
                    seat: s,
                    accent: c.accent,
                    compact: true,
                    boxImageUrl: _seatBoxImages[s.index],
                    isCircle: false,
                    isHostSeat: s.user?.id == room.hostId,
                    videoRenderer: s.user == null
                        ? null
                        : widget.store.liveVideoRendererFor(s.user!.id),
                    mirrorVideo: s.user?.id == myId && widget.store.isLiveFrontCamera,
                    onTap: () => _onSeatTap(room, s, isHost, myId),
                  );
                },
              ),
            ),
          );
        },
      );
    }

    if (room.layout == 'thirteen_round') {
      final LiveSeat hostSeat = room.seats.firstWhere(
        (LiveSeat s) => s.user?.id == room.hostId,
        orElse: () =>
            room.seats.isNotEmpty ? room.seats.first : const LiveSeat(index: 0),
      );
      final List<LiveSeat> existingGuests = room.seats
          .where((LiveSeat s) => s.index != hostSeat.index)
          .toList();
      final List<LiveSeat> twelveGuests = List<LiveSeat>.generate(12, (int i) {
        if (i < existingGuests.length) return existingGuests[i];
        return LiveSeat(index: i + 1);
      });

      return LayoutBuilder(
        builder: (BuildContext _, BoxConstraints box) {
          final double circleSize = math
              .min((box.maxWidth - 24) / 4.0, (box.maxHeight - 28) / 4.0)
              .clamp(48.0, 82.0);

          Widget buildRoundTile(LiveSeat s, {bool host = false}) {
            final bool isHostTile = host || s.user?.id == room.hostId;
            final String hostLabel = s.user?.name ?? room.hostName;
            final Widget circle = SizedBox(
              width: circleSize,
              height: circleSize,
              child: _SeatTile(
                seat: s,
                accent: c.accent,
                compact: true,
                boxImageUrl: _seatBoxImages[s.index],
                isCircle: true,
                isHostSeat: isHostTile,
                videoRenderer: null,
                mirrorVideo: false,
                onTap: () => _onSeatTap(room, s, isHost, myId),
              ),
            );
            if (!isHostTile) return circle;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                circle,
                const SizedBox(height: 3),
                Text(
                  hostLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            );
          }

          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Center(child: buildRoundTile(hostSeat, host: true)),
              const SizedBox(height: 8),
              for (int r = 0; r < 3; r++) ...<Widget>[
                if (r > 0) const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (int col = 0; col < 4; col++)
                      buildRoundTile(twelveGuests[r * 4 + col]),
                  ],
                ),
              ],
            ],
          );
        },
      );
    }

    // Voice Mode Default: 1 Host centered at top + 9 Guest circles (3x3) below
    final LiveSeat hostSeat = room.seats.firstWhere(
      (LiveSeat s) => s.user?.id == room.hostId,
      orElse: () =>
          room.seats.isNotEmpty ? room.seats.first : const LiveSeat(index: 0),
    );
    final List<LiveSeat> guestSeats = room.seats
        .where((LiveSeat s) => s.index != hostSeat.index)
        .take(9)
        .toList();

    return LayoutBuilder(
      builder: (BuildContext _, BoxConstraints box) {
        final double circleSize = math
            .min((box.maxWidth - 20) / 3.0, (box.maxHeight - 28) / 4.0)
            .clamp(54.0, 96.0);

        Widget buildVoiceTile(LiveSeat s, {bool host = false}) {
          final bool isHostTile = host || s.user?.id == room.hostId;
          final String hostLabel = s.user?.name ?? room.hostName;
          final Widget circle = SizedBox(
            width: circleSize,
            height: circleSize,
            child: _SeatTile(
              seat: s,
              accent: c.accent,
              compact: true,
              boxImageUrl: _seatBoxImages[s.index],
              isCircle: true,
              isHostSeat: isHostTile,
              videoRenderer: s.user == null
                  ? null
                  : widget.store.liveVideoRendererFor(s.user!.id),
              mirrorVideo: s.user?.id == myId && widget.store.isLiveFrontCamera,
              onTap: () => _onSeatTap(room, s, isHost, myId),
            ),
          );
          if (!isHostTile) return circle;
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              circle,
              const SizedBox(height: 3),
              Text(
                hostLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          );
        }

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Center(child: buildVoiceTile(hostSeat, host: true)),
            const SizedBox(height: 8),
            for (int r = 0; r < 3; r++) ...<Widget>[
              if (r > 0) const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (int col = 0; col < 3; col++)
                    if (r * 3 + col < guestSeats.length)
                      buildVoiceTile(guestSeats[r * 3 + col])
                    else
                      SizedBox(width: circleSize, height: circleSize),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : c.textPrimary,
        ),
      ),
      selected: selected,
      selectedColor: c.accent,
      onSelected: (_) => onTap(),
    );
  }
}

class _SeatTile extends StatelessWidget {
  const _SeatTile({
    required this.seat,
    required this.accent,
    required this.onTap,
    this.labelOverride,
    this.isBigScreen = false,
    this.compact = false,
    this.transparent = false,
    this.edgeToEdge = false,
    this.bgImageUrl,
    this.bgPreset,
    this.boxImageUrl,
    this.isHostSeat = false,
    this.isCircle = false,
    this.videoRenderer,
    this.mirrorVideo = false,
  });

  final LiveSeat seat;
  final Color accent;
  final VoidCallback onTap;
  final String? labelOverride;
  final bool isBigScreen;
  final bool compact;
  final bool transparent;
  final bool edgeToEdge;
  final String? bgImageUrl;
  final String? bgPreset;
  final String? boxImageUrl;
  final bool isHostSeat;
  final bool isCircle;
  final RTCVideoRenderer? videoRenderer;
  final bool mirrorVideo;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final UserAccount? user = seat.user;
    final bool hasLiveVideo =
        !isCircle && seat.videoOn && videoRenderer != null;
    final String dpUrl = user == null
        ? ''
        : (user.liveAvatarUrl.isNotEmpty
              ? user.liveAvatarUrl
              : user.avatarUrl);
    final String resolvedPic =
        (boxImageUrl != null && boxImageUrl!.isNotEmpty) ? boxImageUrl! : dpUrl;
    final bool hasFullCirclePic =
        isCircle && !hasLiveVideo && user != null && resolvedPic.isNotEmpty;
    final Widget tileContent = InkWell(
      onTap: onTap,
      customBorder: isCircle ? const CircleBorder() : null,
      borderRadius: isCircle || edgeToEdge ? null : BorderRadius.circular(12),
      child: Container(
        width: isCircle ? null : double.infinity,
        height: isCircle ? null : double.infinity,
        padding: hasLiveVideo || edgeToEdge || hasFullCirclePic
            ? EdgeInsets.zero
            : EdgeInsets.all(isCircle ? 4 : 6),
        decoration: BoxDecoration(
          color: transparent
              ? Colors.black.withValues(alpha: 0.10)
              : (isHostSeat
                    ? const Color(0xFFFFD54F).withValues(alpha: 0.14)
                    : (user != null
                          ? accent.withValues(alpha: 0.16)
                          : c.surface.withValues(alpha: 0.85))),
          shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius:
              isCircle || edgeToEdge ? null : BorderRadius.circular(12),
          border: edgeToEdge
              ? null
              : Border.all(
                  color: isHostSeat
                      ? const Color(0xFFFFD54F)
                      : (transparent
                            ? Colors.white.withValues(alpha: 0.35)
                            : (user != null ? accent : c.cardBorder)),
                  width: isHostSeat ? 2.5 : (isBigScreen ? 2 : 1),
                ),
          boxShadow: isHostSeat && !edgeToEdge
              ? <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFFFFD54F).withValues(alpha: 0.35),
                    blurRadius: 10,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: user == null
            ? Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    seat.locked ? Icons.lock_rounded : Icons.add_rounded,
                    color: c.textSecondary,
                    size: compact ? 22 : 28,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    seat.locked ? 'Locked' : (labelOverride ?? 'Request'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.textSecondary,
                      fontSize: compact ? 10.5 : 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              )
            : (isCircle
                  ? ClipOval(child: _buildOccupiedStack(c, user, hasLiveVideo))
                  : ClipRRect(
                      borderRadius: edgeToEdge
                          ? BorderRadius.zero
                          : BorderRadius.circular(11),
                      child: _buildOccupiedStack(c, user, hasLiveVideo),
                    )),
      ),
    );
    if (isCircle) {
      return Center(child: AspectRatio(aspectRatio: 1.0, child: tileContent));
    }
    return tileContent;
  }

  Widget _buildOccupiedStack(
    CalyxColors c,
    UserAccount user,
    bool hasLiveVideo,
  ) {
    final String dpUrl = user.liveAvatarUrl.isNotEmpty
        ? user.liveAvatarUrl
        : user.avatarUrl;
    final String picUrl =
        (boxImageUrl != null && boxImageUrl!.isNotEmpty) ? boxImageUrl! : dpUrl;
    final bool hasPhotoTile = !hasLiveVideo && picUrl.isNotEmpty;
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        if (hasLiveVideo && (bgImageUrl != null || bgPreset != null)) ...<Widget>[
          if (bgImageUrl != null)
            Positioned.fill(
              child: Image.network(
                bgImageUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            )
          else
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: bgPreset == 'sunset'
                        ? const <Color>[
                            Color(0xFF4C1D95),
                            Color(0xFF9D174D),
                            Color(0xFFEA580C),
                          ]
                        : (bgPreset == 'neon'
                              ? const <Color>[
                                  Color(0xFF0F172A),
                                  Color(0xFF312E81),
                                  Color(0xFF065F46),
                                ]
                              : const <Color>[
                                  Color(0xFF020617),
                                  Color(0xFF1E1B4B),
                                  Color(0xFF0F172A),
                                ]),
                  ),
                ),
              ),
            ),
          Center(
            child: FractionallySizedBox(
              widthFactor: edgeToEdge ? 0.76 : 0.80,
              heightFactor: edgeToEdge ? 0.64 : 0.80,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: const Color(0xFFFFD54F),
                    width: 2,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 14,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: RTCVideoView(
                    videoRenderer!,
                    key: ValueKey<String>(
                      'seat_${seat.index}_${videoRenderer.hashCode}_$mirrorVideo',
                    ),
                    mirror: mirrorVideo,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
              ),
            ),
          ),
        ] else if (hasLiveVideo)
          RTCVideoView(
            videoRenderer!,
            key: ValueKey<String>(
              'seat_plain_${seat.index}_${videoRenderer.hashCode}_$mirrorVideo',
            ),
            mirror: mirrorVideo,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
          )
        else if (hasPhotoTile)
          Positioned.fill(
            child: Image.network(
              picUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        if (!isCircle && !edgeToEdge && !isHostSeat)
          Positioned(
            left: 6,
            top: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'LV ${user.level}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        if (isCircle && hasPhotoTile)
          Positioned(
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: seat.muted ? c.danger : accent,
                shape: BoxShape.circle,
              ),
              child: Icon(
                seat.muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                color: Colors.white,
                size: 10,
              ),
            ),
          )
        else if ((hasLiveVideo || hasPhotoTile) && !edgeToEdge && !isCircle)
          Positioned(
            left: 4,
            right: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    seat.muted
                        ? Icons.mic_off_rounded
                        : (hasLiveVideo
                              ? Icons.videocam_rounded
                              : Icons.photo_rounded),
                    color: seat.muted ? c.danger : accent,
                    size: 11,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      user.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else if (!hasLiveVideo && !hasPhotoTile)
          Center(
            child: Padding(
              padding: EdgeInsets.only(top: (isCircle && isHostSeat) ? 12 : 0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Stack(
                    children: <Widget>[
                      CircleAvatar(
                        radius: isBigScreen
                            ? 36
                            : (compact
                                  ? (isCircle && isHostSeat ? 15 : 20)
                                  : 28),
                        backgroundColor: accent.withValues(alpha: 0.25),
                        backgroundImage: picUrl.isNotEmpty
                            ? NetworkImage(picUrl)
                            : null,
                        child: picUrl.isEmpty
                            ? Text(
                                user.name.isNotEmpty
                                    ? user.name[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: c.textPrimary,
                                  fontWeight: FontWeight.w800,
                                  fontSize: isBigScreen
                                      ? 24
                                      : (compact ? 14 : 18),
                                ),
                              )
                            : null,
                      ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: seat.muted ? c.danger : accent,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          seat.muted
                              ? Icons.mic_off_rounded
                              : (seat.videoOn
                                    ? Icons.videocam_rounded
                                    : Icons.mic_rounded),
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        user.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.textPrimary,
                          fontSize: compact ? 11 : 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (user.isVerified)
                      CalyxVerifiedBadge(
                        tier: user.verifiedTier,
                        size: compact ? 11 : 13,
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                CalyxLevelBadge(level: user.level, compact: true),
                if (isBigScreen)
                  Text(
                    'Featured on Big Screen',
                    style: TextStyle(color: accent, fontSize: 11),
                  ),
              ],
            ),
          ),
          ),
      ],
    );
  }
}

class _CircleIconBtn extends StatelessWidget {
  const _CircleIconBtn({
    required this.icon,
    required this.color,
    required this.onTap,
    required this.tooltip,
    this.flipX = false,
    this.badgeCount = 0,
    this.noBox = false,
    this.customIcon,
  });

  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;
  final bool flipX;
  final int badgeCount;
  final bool noBox;
  final Widget? customIcon;

  @override
  Widget build(BuildContext context) {
    final CalyxColors c = context.calyx;
    final Widget iconWidget = customIcon ??
        (flipX
            ? Transform.flip(flipX: true, child: Icon(icon, color: color, size: 21))
            : Icon(icon, color: color, size: 21));
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Container(
              width: 36,
              height: 36,
              decoration: noBox
                  ? null
                  : BoxDecoration(
                      color: c.surface.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBorder),
                    ),
              child: Center(child: iconWidget),
            ),
            if (badgeCount > 0)
              Positioned(
                right: -2,
                top: -2,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.redAccent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GiftStageOverlay extends StatefulWidget {
  const _GiftStageOverlay({super.key, required this.gift});

  final LiveGiftEvent gift;

  @override
  State<_GiftStageOverlay> createState() => _GiftStageOverlayState();
}

class _GiftStageOverlayState extends State<_GiftStageOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  String _resolveFx(String name) {
    final String lower = name.toLowerCase();
    if (lower.contains('jet') ||
        lower.contains('airplane') ||
        lower.contains('flight')) {
      return 'jet';
    }
    if (lower.contains('car') || lower.contains('interstellar')) {
      return 'car';
    }
    if (lower.contains('universe') ||
        lower.contains('galaxy') ||
        lower.contains('planet') ||
        lower.contains('nebula') ||
        lower.contains('disco')) {
      return 'cosmos';
    }
    if (lower.contains('money') ||
        lower.contains('meteor') ||
        lower.contains('confetti')) {
      return 'rain';
    }
    if (lower.contains('whale') || lower.contains('mermaid')) {
      return 'ocean';
    }
    if (lower.contains('lion') ||
        lower.contains('corgi') ||
        lower.contains('kitten') ||
        lower.contains('swan') ||
        lower.contains('panda') ||
        lower.contains('crown') ||
        lower.contains('sunglasses')) {
      return 'animal';
    }
    return 'floral';
  }

  @override
  void initState() {
    super.initState();
    final int ms = widget.gift.points >= 5000
        ? 3900
        : (widget.gift.points >= 500 ? 3200 : 2400);
    _ctrl = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    )..forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final String fx = _resolveFx(widget.gift.giftName);
    final bool isLuxury = widget.gift.points >= 1000;
    final String targetLabel = widget.gift.recipientName.isNotEmpty
        ? ' ➔ ${widget.gift.recipientName}'
        : '';

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (BuildContext context, Widget? _) {
        final double t = _ctrl.value;
        final double fade = t < 0.1
            ? (t / 0.1)
            : (t > 0.85 ? ((1.0 - t) / 0.15).clamp(0.0, 1.0) : 1.0);
        return Opacity(
          opacity: fade,
          child: Stack(
            children: <Widget>[
              if (isLuxury)
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.05,
                        colors: <Color>[
                          const Color(0xFFFFD54F).withValues(alpha: 0.18),
                          const Color(0xFF0B2B22).withValues(alpha: 0.55),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _GiftStagePainter(
                    t: t,
                    fx: fx,
                    emoji: widget.gift.emoji,
                    points: widget.gift.points,
                  ),
                ),
              ),
              Positioned(
                top: 96,
                left: 20,
                right: 20,
                child: Center(
                  child: Opacity(
                    opacity: (0.45 + 0.55 * math.sin(t * math.pi * 6).abs())
                        .clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: 1.0 + 0.06 * math.sin(t * math.pi * 6).abs(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${widget.gift.senderName}$targetLabel',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isLuxury
                                  ? const Color(0xFFFFE082)
                                  : Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: isLuxury ? 20 : 17,
                              letterSpacing: 0.4,
                              shadows: const <Shadow>[
                                Shadow(
                                  color: Colors.black87,
                                  blurRadius: 10,
                                  offset: Offset(0, 2),
                                ),
                                Shadow(
                                  color: Color(0xFFFFD54F),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.gift.emoji} ${widget.gift.giftName} (+${widget.gift.points} 🪙)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              shadows: <Shadow>[
                                Shadow(
                                  color: Colors.black87,
                                  blurRadius: 8,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GiftStagePainter extends CustomPainter {
  const _GiftStagePainter({
    required this.t,
    required this.fx,
    required this.emoji,
    required this.points,
  });

  final double t;
  final String fx;
  final String emoji;
  final int points;

  void _drawEmoji(
    Canvas canvas,
    String text,
    Offset center,
    double size, {
    double angle = 0,
    double alpha = 1.0,
  }) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          color: Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0)),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (angle != 0) canvas.rotate(angle);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final Offset c = Offset(size.width * 0.5, size.height * 0.45);
    final Paint glowPaint = Paint()..style = PaintingStyle.stroke;

    if (fx == 'jet') {
      // High-speed entry -> loop-the-loop ("ghoota") in center -> zoom off top-right
      Offset jetPos(double p) {
        if (p < 0.28) {
          final double k = Curves.easeOut.transform(p / 0.28);
          return Offset(
            -60 + (c.dx + 60) * k,
            size.height * 0.62 - (size.height * 0.62 - (c.dy + 65)) * k,
          );
        } else if (p < 0.72) {
          final double k = (p - 0.28) / 0.44;
          final double theta = math.pi * 0.5 - k * math.pi * 2.0;
          const double rx = 95;
          const double ry = 72;
          return Offset(
            c.dx + math.cos(theta) * rx,
            c.dy + math.sin(theta) * ry,
          );
        } else {
          final double k = Curves.easeIn.transform((p - 0.72) / 0.28);
          return Offset(
            c.dx + (size.width - c.dx + 90) * k,
            (c.dy + 65) - (c.dy + 135) * k,
          );
        }
      }

      // Glowing contrail ribbon
      final Path trail = Path();
      const int samples = 36;
      for (int i = 0; i <= samples; i++) {
        final double p = (t - (samples - i) * 0.008).clamp(0.0, 1.0);
        final Offset pt = jetPos(p);
        if (i == 0) {
          trail.moveTo(pt.dx, pt.dy);
        } else {
          trail.lineTo(pt.dx, pt.dy);
        }
      }
      glowPaint
        ..color = const Color(0xFFFFD54F).withValues(alpha: 0.45)
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(trail, glowPaint);
      glowPaint
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 3.5;
      canvas.drawPath(trail, glowPaint);

      // Sonic ring at loop peak
      if (t > 0.35 && t < 0.75) {
        final double ringK = (t - 0.35) / 0.40;
        glowPaint
          ..color = const Color(0xFF4ADE80)
              .withValues(alpha: (1.0 - ringK) * 0.7)
          ..strokeWidth = 3;
        canvas.drawCircle(c, 30 + ringK * 150, glowPaint);
      }

      final Offset now = jetPos(t);
      final Offset prev = jetPos((t - 0.015).clamp(0.0, 1.0));
      final double heading = math.atan2(now.dy - prev.dy, now.dx - prev.dx);
      _drawEmoji(canvas, emoji, now, 72, angle: heading + 0.35);
      _drawEmoji(
        canvas,
        '✨',
        Offset(
          now.dx - math.cos(heading) * 34,
          now.dy - math.sin(heading) * 34,
        ),
        28,
      );
      return;
    }

    if (fx == 'car') {
      final double x =
          -80 + (size.width + 160) * Curves.easeInOutCubic.transform(t);
      final double y = c.dy + math.sin(t * math.pi * 3) * 26;
      for (int i = 1; i <= 6; i++) {
        final Paint streak = Paint()
          ..color =
              (i.isEven ? const Color(0xFFFFD54F) : const Color(0xFF22C55E))
                  .withValues(alpha: 0.55 - i * 0.07)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(x - i * 24, y + (i - 3) * 7),
          Offset(x - i * 24 - 45, y + (i - 3) * 7),
          streak,
        );
      }
      _drawEmoji(canvas, emoji, Offset(x, y), 76);
      _drawEmoji(canvas, '💨', Offset(x - 48, y + 10), 34);
      return;
    }

    if (fx == 'ocean') {
      final double x = -70 + (size.width + 140) * t;
      final double y = c.dy - math.sin(t * math.pi * 2) * 95;
      for (int i = 0; i < 10; i++) {
        final double bt = ((t * 1.4 - i * 0.07)).clamp(0.0, 1.0);
        final double bx = x - i * 18;
        final double by = y + math.sin(bt * math.pi) * 25;
        canvas.drawCircle(
          Offset(bx, by),
          4.0 + (i % 3) * 2.0,
          Paint()..color = Colors.lightBlueAccent.withValues(alpha: 0.55),
        );
      }
      _drawEmoji(
        canvas,
        emoji,
        Offset(x, y),
        74,
        angle: math.cos(t * math.pi * 2) * 0.25,
      );
      return;
    }

    if (fx == 'rain') {
      final String dropEmoji = points >= 2000
          ? emoji
          : (emoji == '🔫' ? '💵' : emoji);
      for (int i = 0; i < 26; i++) {
        final double seed = (i * 0.6180339887) % 1.0;
        final double speed = 0.75 + (i % 4) * 0.22;
        final double fall = (t * speed + seed * 0.45) % 1.0;
        final double x = seed * size.width + math.sin(fall * 6 + i) * 16;
        final double y = -40 + fall * (size.height + 80);
        _drawEmoji(
          canvas,
          i % 4 == 0 ? '✨' : dropEmoji,
          Offset(x, y),
          24 + (i % 3) * 8.0,
          alpha: 0.9,
        );
      }
      final double scale = 0.8 + math.sin(t * math.pi) * 0.45;
      _drawEmoji(canvas, emoji, c, 64 * scale);
      return;
    }

    if (fx == 'cosmos') {
      for (int r = 1; r <= 3; r++) {
        final double radius =
            ((t * 1.3 + r * 0.25) % 1.0) * (size.width * 0.55);
        glowPaint
          ..color =
              (r.isEven ? const Color(0xFFFFD54F) : const Color(0xFF4ADE80))
                  .withValues(
                    alpha: (1.0 - radius / (size.width * 0.55)) * 0.65,
                  )
          ..strokeWidth = 3.0;
        canvas.drawCircle(c, radius, glowPaint);
      }
      for (int i = 0; i < 12; i++) {
        final double a = t * math.pi * 2.5 + (i * math.pi * 2 / 12);
        final double dist = 70 + (i % 3) * 38.0;
        _drawEmoji(
          canvas,
          i.isEven ? '✨' : '⭐',
          Offset(c.dx + math.cos(a) * dist, c.dy + math.sin(a) * dist),
          22,
        );
      }
      final double pulse = 1.0 + math.sin(t * math.pi * 4) * 0.14;
      _drawEmoji(canvas, emoji, c, 82 * pulse);
      return;
    }

    for (int r = 0; r < 2; r++) {
      final double ring = ((t * 1.5 + r * 0.4) % 1.0);
      glowPaint
        ..color = const Color(0xFFFFD54F).withValues(alpha: (1.0 - ring) * 0.65)
        ..strokeWidth = 3.0;
      canvas.drawCircle(c, 35 + ring * 110, glowPaint);
    }
    for (int i = 0; i < 10; i++) {
      final double a = t * math.pi * 2 + (i * math.pi * 2 / 10);
      final double dist = 55 + math.sin(t * math.pi) * 65;
      _drawEmoji(
        canvas,
        i.isEven ? emoji : '✨',
        Offset(c.dx + math.cos(a) * dist, c.dy + math.sin(a) * dist),
        24,
        alpha: 1.0 - t * 0.3,
      );
    }
    final double scale = t < 0.2
        ? Curves.elasticOut.transform(t / 0.2)
        : 1.0 + math.sin(t * math.pi * 3) * 0.08;
    _drawEmoji(canvas, emoji, c, 78 * scale);
  }

  @override
  bool shouldRepaint(covariant _GiftStagePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.emoji != emoji || oldDelegate.fx != fx;
}

class _LayoutThumbPainter extends CustomPainter {
  const _LayoutThumbPainter({
    required this.layoutId,
    required this.fillColor,
    required this.highlightColor,
  });

  final String layoutId;
  final Color fillColor;
  final Color highlightColor;

  void _box(Canvas canvas, double l, double t, double w, double h, Paint p) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(l, t, w, h),
        const Radius.circular(3),
      ),
      p,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final Paint p1 = Paint()..color = fillColor;
    final Paint p2 = Paint()..color = highlightColor;
    const double g = 2.5;

    switch (layoutId) {
      case 'stage':
        _box(canvas, 0, 0, w, h, p1);
      case 'fluid_panel':
        _box(canvas, 0, 0, w, h, p1);
        final double pw = w * 0.30;
        final double ph = h * 0.22;
        _box(canvas, w - pw - 2, h - ph * 2 - 4, pw, ph, p2);
        _box(canvas, w - pw - 2, h - ph - 2, pw, ph, p2);
      case 'fluid_grid':
        final double lw = (w - g) * 0.54;
        final double rw = w - lw - g;
        final double rh = (h - g) / 2;
        _box(canvas, 0, 0, lw, h, p1);
        _box(canvas, lw + g, 0, rw, rh, p1);
        _box(canvas, lw + g, rh + g, rw, rh, p1);
      case 'nine_seat':
        final double cw = (w - g * 2) / 3;
        final double ch = (h * 0.72 - g * 2) / 3;
        final double topOff = (h - (ch * 3 + g * 2)) / 2;
        for (int r = 0; r < 3; r++) {
          for (int c = 0; c < 3; c++) {
            _box(canvas, c * (cw + g), topOff + r * (ch + g), cw, ch, p1);
          }
        }
      case 'thirteen_round':
        final double rad = math.min((w - g * 3) / 8, (h - g * 3) / 8);
        canvas.drawCircle(Offset(w / 2, rad + 2), rad, p1);
        final double rowStartY = rad * 2 + 6;
        final double stepX = (w - rad * 2) / 3;
        final double stepY = (h - rowStartY - rad * 2) / 2;
        for (int r = 0; r < 3; r++) {
          for (int c = 0; c < 4; c++) {
            canvas.drawCircle(
              Offset(rad + c * stepX, rowStartY + rad + r * stepY),
              rad * 0.85,
              p1,
            );
          }
        }
      case 'big_screen':
        final double lw = (w - g) * 0.65;
        final double rw = w - lw - g;
        final double rh = (h - g * 2) / 3;
        _box(canvas, 0, 0, lw, h, p1);
        for (int r = 0; r < 3; r++) {
          _box(canvas, lw + g, r * (rh + g), rw, rh, p1);
        }
      case 'side_by_side':
        final double tw = (w - g) / 2;
        final double th = h * 0.34;
        _box(canvas, 0, 2, tw, th, p1);
        _box(canvas, tw + g, 2, tw, th, p1);
        final double cw = (w - g * 3) / 4;
        final double ch = (h * 0.38 - g) / 2;
        for (int r = 0; r < 2; r++) {
          for (int c = 0; c < 4; c++) {
            _box(canvas, c * (cw + g), th + 6 + r * (ch + g), cw, ch, p1);
          }
        }
      case 'spotlight':
        final double th = h * 0.32;
        _box(canvas, 0, 2, w, th, p1);
        final double cw = (w - g * 3) / 4;
        final double ch = (h * 0.38 - g) / 2;
        for (int r = 0; r < 2; r++) {
          for (int c = 0; c < 4; c++) {
            _box(canvas, c * (cw + g), th + 6 + r * (ch + g), cw, ch, p1);
          }
        }
      case 'roundtable_1':
        _box(canvas, 0, 0, w, h, p1);
        final double sw = w * 0.22;
        final double sh = (h * 0.72 - g * 3) / 4;
        final double topOff = (h - (sh * 4 + g * 3)) / 2;
        for (int r = 0; r < 4; r++) {
          _box(canvas, 2, topOff + r * (sh + g), sw, sh, p2);
          _box(canvas, w - sw - 2, topOff + r * (sh + g), sw, sh, p2);
        }
      case 'roundtable_2':
        final double sw = w * 0.24;
        final double cw = w - sw * 2 - g * 2;
        final double sh = (h * 0.72 - g * 3) / 4;
        final double topOff = (h - (sh * 4 + g * 3)) / 2;
        _box(canvas, sw + g, topOff, cw, h - topOff * 2, p1);
        for (int r = 0; r < 4; r++) {
          _box(canvas, 0, topOff + r * (sh + g), sw, sh, p1);
          _box(canvas, w - sw, topOff + r * (sh + g), sw, sh, p1);
        }
      case 'pk':
      default:
        final double tw = (w - g) / 2;
        _box(canvas, 0, h * 0.15, tw, h * 0.7, p1);
        _box(canvas, tw + g, h * 0.15, tw, h * 0.7, p2);
    }
  }

  @override
  bool shouldRepaint(covariant _LayoutThumbPainter oldDelegate) =>
      oldDelegate.layoutId != layoutId || oldDelegate.fillColor != fillColor;
}
