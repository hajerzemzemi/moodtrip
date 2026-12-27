import 'package:flutter/material.dart';

import '../data/contracts.dart';

/// Gère l'attente et le message d'erreur d'une action asynchrone.
mixin AsyncAction<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  /// Renvoie vrai si l'action a réussi.
  Future<bool> run(Future<void> Function() action) async {
    if (busy) return false;
    setState(() {
      busy = true;
      error = null;
    });
    String? message;
    try {
      await action();
    } on AppException catch (e) {
      message = e.message;
    } catch (e, stack) {
      debugPrint('Erreur inattendue : $e\n$stack');
      message = 'Une erreur inattendue est survenue. Réessayez.';
    }
    if (mounted) {
      setState(() {
        busy = false;
        error = message;
      });
    }
    return message == null;
  }
}

class BusyButton extends StatelessWidget {
  const BusyButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });
  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : Text(label),
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.validator,
    this.helper,
    this.isNew = false,
  });
  final TextEditingController controller;
  final FormFieldValidator<String> validator;
  final String? helper;
  final bool isNew;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    validator: widget.validator,
    obscureText: _hidden,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    decoration: InputDecoration(
      labelText: 'Mot de passe',
      helperText: widget.helper,
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _hidden ? 'Afficher' : 'Masquer',
        onPressed: () => setState(() => _hidden = !_hidden),
        icon: Icon(
          _hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}
