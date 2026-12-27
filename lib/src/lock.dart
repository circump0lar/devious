import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'i18n.dart';

/// Stockage chiffré du code PIN de l'application (non lié au verrouillage
/// système de l'appareil).
class PinStore {
  const PinStore([this._storage = const FlutterSecureStorage()]);

  static const _key = 'devious.app-pin.v1';

  final FlutterSecureStorage _storage;

  Future<bool> hasPin() async {
    final value = await _storage.read(key: _key);
    return value != null && value.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final hash = sha256.convert(utf8.encode(pin)).toString();
    await _storage.write(key: _key, value: hash);
  }

  Future<bool> verify(String pin) async {
    final stored = await _storage.read(key: _key);
    if (stored == null || stored.isEmpty) return false;
    final hash = sha256.convert(utf8.encode(pin)).toString();
    return stored == hash;
  }

  Future<void> clear() async {
    await _storage.delete(key: _key);
  }
}

/// Écran de déverrouillage par code PIN.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.onUnlocked,
    this.pinStore = const PinStore(),
  });

  final VoidCallback onUnlocked;
  final PinStore pinStore;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final TextEditingController _controller = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pin = _controller.text.trim();
    if (pin.length < 4) {
      setState(() => _error = context.t('lock.tooShort'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.pinStore.verify(pin);
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _busy = false;
        _error = context.t('lock.wrong');
        _controller.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 48, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  context.t('lock.title'),
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _controller,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: context.t('lock.pin'),
                    errorText: _error,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(context.t('action.confirm')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}