import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';

/// PIN pad numerik 0-9 dengan tombol backspace.
///
/// Tampilkan dot indikator di atas pad. Memanggil [onChanged] setiap
/// PIN berubah, dan [onSubmit] otomatis saat panjang PIN mencapai
/// [maxLength].
class PinPad extends StatefulWidget {
  const PinPad({
    super.key,
    this.minLength = 4,
    this.maxLength = 6,
    required this.onSubmit,
    this.onChanged,
    this.errorText,
    this.title,
    this.subtitle,
  });

  final int minLength;
  final int maxLength;
  final ValueChanged<String> onSubmit;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final String? title;
  final String? subtitle;

  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String _pin = '';

  void _addDigit(String d) {
    if (_pin.length >= widget.maxLength) return;
    HapticFeedback.lightImpact();
    setState(() => _pin += d);
    widget.onChanged?.call(_pin);
    if (_pin.length >= widget.maxLength) {
      // Auto-submit saat sampai max length
      Future.microtask(() => widget.onSubmit(_pin));
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    HapticFeedback.lightImpact();
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
    widget.onChanged?.call(_pin);
  }

  void _submit() {
    if (_pin.length < widget.minLength) return;
    widget.onSubmit(_pin);
  }

  /// Reset state PIN dari luar (mis. setelah salah PIN).
  // ignore: unused_element
  void clear() {
    setState(() => _pin = '');
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.title != null) ...[
          Text(
            widget.title!,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
        ],
        if (widget.subtitle != null)
          Text(
            widget.subtitle!,
            style: TextStyle(color: Colors.grey[600], fontSize: 13),
          ),
        const SizedBox(height: 24),
        // Dot indikator
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.maxLength, (i) {
            final filled = i < _pin.length;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 6),
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? AppColors.primary : Colors.transparent,
                border: Border.all(
                  color: widget.errorText != null
                      ? AppColors.danger
                      : AppColors.primary,
                  width: 1.5,
                ),
              ),
            );
          }),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.errorText!,
            style: const TextStyle(color: AppColors.danger, fontSize: 12),
          ),
        ],
        const SizedBox(height: 24),
        // Pad 3x4
        for (var row = 0; row < 4; row++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(3, (col) {
                final n = row * 3 + col + 1;
                if (row == 3 && col == 0) {
                  return const _PadButton.empty(); // kosong di kiri-bawah
                }
                if (row == 3 && col == 1) {
                  return _PadButton.digit('0', () => _addDigit('0'));
                }
                if (row == 3 && col == 2) {
                  return _PadButton.icon(
                    Icons.backspace_outlined,
                    _backspace,
                    onLongPress: () {
                      setState(() => _pin = '');
                      widget.onChanged?.call(_pin);
                    },
                  );
                }
                return _PadButton.digit(n.toString(), () => _addDigit('$n'));
              }),
            ),
          ),
        if (_pin.length >= widget.minLength &&
            _pin.length < widget.maxLength) ...[
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _submit,
            child: const Text('OK'),
          ),
        ],
      ],
    );
  }
}

class _PadButton extends StatelessWidget {
  const _PadButton.digit(this.label, this.onTap)
      : icon = null,
        empty = false,
        onLongPress = null;

  const _PadButton.icon(this.icon, this.onTap, {this.onLongPress})
      : label = null,
        empty = false;

  const _PadButton.empty()
      : label = null,
        icon = null,
        empty = true,
        onTap = null,
        onLongPress = null;

  final String? label;
  final IconData? icon;
  final bool empty;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    if (empty) {
      return const SizedBox(width: 72, height: 72);
    }
    return Padding(
      padding: const EdgeInsets.all(6),
      child: SizedBox(
        width: 72,
        height: 72,
        child: Material(
          color: Colors.grey.shade100,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            onLongPress: onLongPress,
            child: Center(
              child: label != null
                  ? Text(
                      label!,
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w500),
                    )
                  : Icon(icon, size: 24, color: Colors.grey[800]),
            ),
          ),
        ),
      ),
    );
  }
}
