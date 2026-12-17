// SPDX-License-Identifier: MIT
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:deviceotp_core/deviceotp_core.dart';
import '../theme.dart';

enum TokenMenu { favorite, rename, moveUp, moveDown, showQr, delete }

class TokenTile extends StatelessWidget {
  final Token token;
  final int nowSeconds;
  final bool hidden;
  final VoidCallback onTapCode;
  final VoidCallback onHotp;
  final void Function(TokenMenu) onMenu;

  const TokenTile({
    super.key,
    required this.token,
    required this.nowSeconds,
    required this.hidden,
    required this.onTapCode,
    required this.onHotp,
    required this.onMenu,
  });

  String _group(String c) {
    if (c.length < 6) return c;
    final h = c.length ~/ 2;
    return '${c.substring(0, h)} ${c.substring(h)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isTotp = token.type == OtpType.totp;
    final remaining = isTotp ? secondsRemaining(nowSeconds, token.period) : 0;
    final code = token.codeAt(nowSeconds);
    final urgent = isTotp && remaining <= 5;
    final display = hidden ? '••• •••' : _group(code);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(token.title(),
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (token.deviceBound)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(Icons.lock, size: 14, color: Colors.grey),
                        ),
                      if (token.favorite)
                        const Padding(
                          padding: EdgeInsets.only(left: 4),
                          child: Icon(Icons.star, size: 14, color: Colors.amber),
                        ),
                    ],
                  ),
                  if (token.account.isNotEmpty && token.account != token.issuer)
                    Text(token.account,
                        style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13),
                        overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: onTapCode,
                    borderRadius: BorderRadius.circular(6),
                    child: Text(
                      display,
                      style: codeStyle.copyWith(color: urgent ? cs.error : cs.primary),
                    ),
                  ),
                ],
              ),
            ),
            if (isTotp)
              SizedBox(
                width: 44,
                height: 44,
                child: CustomPaint(
                  painter: _RingPainter(
                    fraction: remaining / token.period,
                    remaining: remaining,
                    color: urgent ? cs.error : cs.primary,
                    track: cs.surfaceContainerHighest,
                  ),
                ),
              )
            else
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Next code',
                onPressed: onHotp,
              ),
            PopupMenuButton<TokenMenu>(
              onSelected: onMenu,
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: TokenMenu.favorite,
                    child: Text(token.favorite ? 'Unfavorite' : 'Favorite')),
                const PopupMenuItem(value: TokenMenu.rename, child: Text('Rename')),
                const PopupMenuItem(value: TokenMenu.moveUp, child: Text('Move up')),
                const PopupMenuItem(value: TokenMenu.moveDown, child: Text('Move down')),
                const PopupMenuItem(value: TokenMenu.showQr, child: Text('Show QR')),
                const PopupMenuItem(value: TokenMenu.delete, child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final int remaining;
  final Color color;
  final Color track;
  _RingPainter({required this.fraction, required this.remaining, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = track;
    canvas.drawCircle(c, r, base);
    final prog = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -pi / 2,
        2 * pi * fraction.clamp(0.0, 1.0), false, prog);
    final tp = TextPainter(
      text: TextSpan(text: '$remaining', style: TextStyle(color: color, fontSize: 13)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.remaining != remaining || o.fraction != fraction;
}
